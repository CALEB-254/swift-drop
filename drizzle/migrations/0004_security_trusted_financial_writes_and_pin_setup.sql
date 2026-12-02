ALTER FUNCTION public.enforce_package_field_immutability() SECURITY INVOKER;
CREATE OR REPLACE FUNCTION public.enforce_package_field_immutability() RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path=public AS $$
DECLARE v_uid uuid:=auth.uid();
BEGIN
  IF current_user IN ('postgres','service_role') OR public.is_admin(v_uid) THEN RETURN NEW; END IF;
  IF NEW.cost IS DISTINCT FROM OLD.cost OR NEW.commission IS DISTINCT FROM OLD.commission OR NEW.payment_status IS DISTINCT FROM OLD.payment_status OR NEW.mpesa_receipt_number IS DISTINCT FROM OLD.mpesa_receipt_number OR NEW.package_value IS DISTINCT FROM OLD.package_value OR NEW.paid_at IS DISTINCT FROM OLD.paid_at OR NEW.checkout_request_id IS DISTINCT FROM OLD.checkout_request_id OR NEW.cod_amount IS DISTINCT FROM OLD.cod_amount OR NEW.cod_collected IS DISTINCT FROM OLD.cod_collected OR NEW.fee_on_delivery IS DISTINCT FROM OLD.fee_on_delivery OR NEW.fee_collected IS DISTINCT FROM OLD.fee_collected OR NEW.fee_collected_at IS DISTINCT FROM OLD.fee_collected_at OR NEW.payment_balance_due IS DISTINCT FROM OLD.payment_balance_due OR NEW.original_paid_amount IS DISTINCT FROM OLD.original_paid_amount OR NEW.pending_conversion_type IS DISTINCT FROM OLD.pending_conversion_type OR NEW.pending_conversion_cost IS DISTINCT FROM OLD.pending_conversion_cost OR NEW.pending_conversion_balance IS DISTINCT FROM OLD.pending_conversion_balance OR NEW.user_id IS DISTINCT FROM OLD.user_id OR NEW.tracking_number IS DISTINCT FROM OLD.tracking_number OR NEW.release_code IS DISTINCT FROM OLD.release_code THEN
    RAISE EXCEPTION 'Financial fields can only be modified by authorized backend operations';
  END IF;
  RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.enforce_package_field_immutability() FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.enforce_package_field_immutability() TO service_role;

CREATE OR REPLACE FUNCTION public.setup_pochi_security(_pin text,_question text,_answer text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,extensions AS $$
DECLARE v_uid uuid:=auth.uid(); v_rows integer;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  IF _pin IS NULL OR _pin !~ '^[0-9]{4}$' THEN RAISE EXCEPTION 'PIN must be 4 digits'; END IF;
  IF coalesce(trim(_question),'')='' OR coalesce(trim(_answer),'')='' THEN RAISE EXCEPTION 'Security question and answer are required'; END IF;
  INSERT INTO public.wallets(user_id,pin_hash,security_question,security_answer_hash) VALUES(v_uid,crypt(_pin,gen_salt('bf')),_question,crypt(lower(trim(_answer)),gen_salt('bf')))
  ON CONFLICT(user_id) DO UPDATE SET pin_hash=EXCLUDED.pin_hash,security_question=EXCLUDED.security_question,security_answer_hash=EXCLUDED.security_answer_hash,updated_at=now() WHERE wallets.pin_hash IS NULL;
  GET DIAGNOSTICS v_rows=ROW_COUNT;
  IF v_rows=0 THEN RAISE EXCEPTION 'Pochi security is already configured'; END IF;
  RETURN jsonb_build_object('success',true);
END $$;
REVOKE ALL ON FUNCTION public.setup_pochi_security(text,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.setup_pochi_security(text,text,text) TO authenticated,service_role;

CREATE OR REPLACE FUNCTION public.audit_security_changes() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
BEGIN
  IF TG_TABLE_NAME='rate_limit_hits' THEN
    IF NEW.blocked THEN INSERT INTO public.audit_logs(admin_id,action,target_table,target_id,new_values) VALUES(NEW.user_id,'rate_limit_blocked','rate_limit_hits',NEW.endpoint,jsonb_build_object('endpoint',NEW.endpoint)); END IF;
  ELSE
    INSERT INTO public.audit_logs(admin_id,action,target_table,target_id,new_values) VALUES(auth.uid(),'role_'||lower(TG_OP),TG_TABLE_NAME,CASE WHEN TG_OP='DELETE' THEN OLD.user_id::text ELSE NEW.user_id::text END,jsonb_build_object('operation',TG_OP));
  END IF;
  IF TG_OP='DELETE' THEN RETURN OLD; END IF;
  RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.audit_security_changes() FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.audit_security_changes() TO service_role;
CREATE TRIGGER trg_audit_rate_limit AFTER INSERT ON public.rate_limit_hits FOR EACH ROW EXECUTE FUNCTION public.audit_security_changes();
CREATE TRIGGER trg_audit_user_roles AFTER INSERT OR UPDATE OR DELETE ON public.user_roles FOR EACH ROW EXECUTE FUNCTION public.audit_security_changes();
CREATE TRIGGER trg_audit_admin_levels AFTER INSERT OR UPDATE OR DELETE ON public.admin_levels FOR EACH ROW EXECUTE FUNCTION public.audit_security_changes();