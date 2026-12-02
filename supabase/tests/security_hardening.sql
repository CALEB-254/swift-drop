-- Read-only catalog regression checks; each row must return passed=true.
SELECT 'anonymous cannot call the limiter' AS rule,
  NOT has_function_privilege('anon','public.check_rate_limit(text,text,integer,integer,integer,text,uuid)','EXECUTE') AS passed
UNION ALL SELECT 'clients cannot pay without a PIN',
  NOT has_function_privilege('authenticated','public.pay_with_pochi(uuid[])','EXECUTE')
UNION ALL SELECT 'public tracking remains available',
  has_function_privilege('anon','public.get_public_tracking(text)','EXECUTE')
UNION ALL SELECT 'tracking can persist rate limits',
  (SELECT provolatile='v' FROM pg_proc WHERE oid='public.get_public_tracking(text)'::regprocedure)
UNION ALL SELECT 'financial guard preserves trusted writer identity',
  (SELECT NOT prosecdef FROM pg_proc WHERE oid='public.enforce_package_field_immutability()'::regprocedure)
UNION ALL SELECT 'limiter rows are private',
  (SELECT relrowsecurity FROM pg_class WHERE oid='public.rate_limit_hits'::regclass);