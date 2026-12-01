CREATE OR REPLACE FUNCTION public.check_rate_limit(_bucket_key text, _endpoint text, _max_hits integer, _window_seconds integer, _lockout_seconds integer DEFAULT 0, _ip text DEFAULT NULL, _user_id uuid DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_hits integer; v_first_hit timestamptz; v_retry integer;
BEGIN
  IF _bucket_key IS NULL OR length(_bucket_key)>512 OR _max_hits<1 OR _window_seconds<1 THEN RAISE EXCEPTION 'Invalid limiter configuration'; END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended(_endpoint || ':' || _bucket_key, 0));
  SELECT count(*),min(hit_at) INTO v_hits,v_first_hit FROM public.rate_limit_hits WHERE bucket_key=_bucket_key AND endpoint=_endpoint AND NOT blocked AND hit_at>now()-make_interval(secs=>GREATEST(_window_seconds,_lockout_seconds));
  IF v_hits>=_max_hits THEN
    v_retry:=GREATEST(1,ceil(extract(epoch FROM v_first_hit+make_interval(secs=>GREATEST(_window_seconds,_lockout_seconds))-now()))::integer);
    INSERT INTO public.rate_limit_hits(bucket_key,endpoint,ip_address,user_id,blocked) VALUES(_bucket_key,_endpoint,_ip,_user_id,true);
    RETURN jsonb_build_object('allowed',false,'retry_after',v_retry,'hits',v_hits);
  END IF;
  INSERT INTO public.rate_limit_hits(bucket_key,endpoint,ip_address,user_id) VALUES(_bucket_key,_endpoint,_ip,_user_id);
  RETURN jsonb_build_object('allowed',true,'retry_after',0,'hits',v_hits+1);
END $$;
REVOKE ALL ON FUNCTION public.check_rate_limit(text,text,integer,integer,integer,text,uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.check_rate_limit(text,text,integer,integer,integer,text,uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.get_public_tracking(_tracking_number text) RETURNS jsonb LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path=public AS $$
DECLARE p record; events jsonb; v_result jsonb;
BEGIN
  IF _tracking_number IS NULL OR length(_tracking_number)>80 THEN RETURN jsonb_build_object('found',false); END IF;
  v_result:=public.check_rate_limit('tracking:'||lower(trim(_tracking_number)),'public_tracking',30,3600,0);
  IF NOT (v_result->>'allowed')::boolean THEN RETURN jsonb_build_object('found',false,'reason','rate_limited','retry_after',v_result->'retry_after'); END IF;
  SELECT * INTO p FROM public.packages WHERE lower(tracking_number)=lower(trim(_tracking_number)) LIMIT 1;
  IF NOT FOUND THEN RETURN jsonb_build_object('found',false); END IF;
  SELECT coalesce(jsonb_agg(jsonb_build_object('id',n.id,'title',initcap(replace(n.type,'_',' ')),'message','Package status updated.','type',n.type,'created_at',n.created_at) ORDER BY n.created_at),'[]'::jsonb) INTO events
  FROM (SELECT DISTINCT ON (type) id,type,created_at FROM public.notifications WHERE tracking_number=p.tracking_number AND type IN ('delivery_created','pending','picked_up','in_transit','dropped_at_agent','out_for_delivery','awaiting_payment','delivered','cancelled','refunded') ORDER BY type,created_at) n;
  RETURN jsonb_build_object('found',true,'tracking_number',p.tracking_number,'status',p.status,'delivery_type',p.delivery_type,'pickup_point',CASE WHEN p.delivery_type='doorstep' THEN NULL ELSE p.pickup_point END,'destination',CASE WHEN p.delivery_type='doorstep' THEN 'Doorstep delivery' ELSE coalesce(p.pickup_point,'Agent pickup') END,'created_at',p.created_at,'updated_at',p.updated_at,'events',events);
END $$;
REVOKE ALL ON FUNCTION public.get_public_tracking(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_public_tracking(text) TO anon,authenticated,service_role;

CREATE OR REPLACE FUNCTION public.get_shared_tracking(_token text,_pin text DEFAULT NULL) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,extensions AS $$
DECLARE l record; v_limit jsonb;
BEGIN
  IF _token IS NULL OR length(_token)>64 OR length(coalesce(_pin,''))>6 THEN RETURN jsonb_build_object('found',false,'reason','invalid'); END IF;
  v_limit:=public.check_rate_limit('shared:'||_token,'shared_tracking',30,3600,0);
  IF NOT (v_limit->>'allowed')::boolean THEN RETURN jsonb_build_object('found',false,'reason','rate_limited','retry_after',v_limit->'retry_after'); END IF;
  SELECT * INTO l FROM public.tracking_links WHERE token=_token LIMIT 1;
  IF NOT FOUND THEN RETURN jsonb_build_object('found',false,'reason','invalid'); END IF;
  IF l.revoked THEN RETURN jsonb_build_object('found',false,'reason','revoked'); END IF;
  IF l.expires_at IS NOT NULL AND l.expires_at<now() THEN RETURN jsonb_build_object('found',false,'reason','expired'); END IF;
  IF l.pin_hash IS NOT NULL THEN
    IF _pin IS NULL OR _pin='' THEN RETURN jsonb_build_object('found',false,'reason','pin_required'); END IF;
    IF l.pin_hash<>crypt(_pin,l.pin_hash) THEN RETURN jsonb_build_object('found',false,'reason','bad_pin'); END IF;
  END IF;
  UPDATE public.tracking_links SET view_count=view_count+1,last_viewed_at=now() WHERE id=l.id;
  RETURN public.get_public_tracking(l.tracking_number);
END $$;
REVOKE ALL ON FUNCTION public.get_shared_tracking(text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_shared_tracking(text,text) TO anon,authenticated,service_role;

CREATE OR REPLACE FUNCTION public.handle_new_user() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
BEGIN
  INSERT INTO public.profiles(user_id,full_name,phone,role) VALUES(NEW.id,coalesce(NEW.raw_user_meta_data->>'full_name',split_part(NEW.email,'@',1),'User'),coalesce(NEW.raw_user_meta_data->>'phone',''),'sender'::public.user_role) ON CONFLICT(user_id) DO NOTHING;
  INSERT INTO public.user_roles(user_id,role) VALUES(NEW.id,'sender'::public.user_role) ON CONFLICT(user_id,role) DO NOTHING;
  RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.handle_new_user() FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.handle_new_user() TO service_role;