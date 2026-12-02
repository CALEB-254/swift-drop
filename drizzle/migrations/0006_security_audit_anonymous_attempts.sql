CREATE OR REPLACE FUNCTION public.audit_security_changes() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
BEGIN
  IF TG_TABLE_NAME='rate_limit_hits' THEN
    IF NEW.blocked AND NEW.user_id IS NOT NULL THEN INSERT INTO public.audit_logs(admin_id,action,target_table,target_id,new_values) VALUES(NEW.user_id,'rate_limit_blocked','rate_limit_hits',NEW.endpoint,jsonb_build_object('endpoint',NEW.endpoint)); END IF;
  ELSIF auth.uid() IS NOT NULL THEN
    INSERT INTO public.audit_logs(admin_id,action,target_table,target_id,new_values) VALUES(auth.uid(),'role_'||lower(TG_OP),TG_TABLE_NAME,CASE WHEN TG_OP='DELETE' THEN OLD.user_id::text ELSE NEW.user_id::text END,jsonb_build_object('operation',TG_OP));
  END IF;
  IF TG_OP='DELETE' THEN RETURN OLD; END IF;
  RETURN NEW;
END $$;