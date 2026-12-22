-- Staging candidate. Apply only after trusted officer role provisioning and review.
BEGIN;
ALTER TABLE public.driver_applications ENABLE ROW LEVEL SECURITY;
-- Remove all legacy recruitment policies (including duplicate permissive policies).
DO $$ DECLARE p record; BEGIN
  FOR p IN SELECT policyname FROM pg_policies WHERE schemaname='public' AND tablename='driver_applications' LOOP
    EXECUTE format('DROP POLICY %I ON public.driver_applications', p.policyname);
  END LOOP;
END $$;
CREATE POLICY recruitment_submit_pending ON public.driver_applications FOR INSERT TO anon, authenticated
WITH CHECK (application_status='pending' AND approved_by IS NULL AND approved_at IS NULL AND driver_id IS NULL AND generated_driver_code IS NULL AND rejection_remarks IS NULL);
CREATE POLICY recruitment_officer_read ON public.driver_applications FOR SELECT TO authenticated
USING ((auth.jwt()->'app_metadata'->>'role')='officer');
-- Direct updates and deletes are not needed by the frontend.
REVOKE UPDATE, DELETE ON public.driver_applications FROM anon, authenticated;

UPDATE storage.buckets SET public=false, file_size_limit=5242880,
  allowed_mime_types=ARRAY['image/jpeg','image/png','image/webp','application/pdf']
WHERE id='driver-documents';
DROP POLICY IF EXISTS "recruitment_anon_upload_docs" ON storage.objects;
DROP POLICY IF EXISTS "recruitment_public_read_docs" ON storage.objects;
DROP POLICY IF EXISTS "allow_public_read" ON storage.objects;
DROP POLICY IF EXISTS "public_upload_driver_docs" ON storage.objects;
DROP POLICY IF EXISTS "public_read_driver_docs" ON storage.objects;
DROP POLICY IF EXISTS "officer_manage_driver_docs" ON storage.objects;
DROP POLICY IF EXISTS "allow_public_upload" ON storage.objects;
DROP POLICY IF EXISTS "Public can upload driver documents" ON storage.objects;
DROP POLICY IF EXISTS "Officers can read driver documents" ON storage.objects;
DROP POLICY IF EXISTS "anon_can_upload_docs" ON storage.objects;
DROP POLICY IF EXISTS "public_can_read_docs" ON storage.objects;
DROP POLICY IF EXISTS recruitment_private_upload ON storage.objects;
DROP POLICY IF EXISTS recruitment_private_read ON storage.objects;
CREATE POLICY recruitment_private_upload ON storage.objects FOR INSERT TO anon, authenticated
WITH CHECK (bucket_id='driver-documents' AND (storage.foldername(name))[1] IN ('photos','aadhaar','licences','police','address'));
CREATE POLICY recruitment_private_read ON storage.objects FOR SELECT TO authenticated
USING (bucket_id='driver-documents' AND (auth.jwt()->'app_metadata'->>'role')='officer');

CREATE OR REPLACE FUNCTION public.approve_driver_application(p_application_id uuid, p_auth_user_id uuid, p_generated_code text, p_approved_by text)
RETURNS json LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_app public.driver_applications%ROWTYPE; v_driver_id uuid;
BEGIN
  SELECT * INTO v_app FROM public.driver_applications WHERE id=p_application_id FOR UPDATE;
  IF NOT FOUND OR v_app.application_status IS DISTINCT FROM 'pending' THEN
    RETURN json_build_object('success',false,'error','Application missing or already processed');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM auth.users WHERE id=p_auth_user_id AND lower(email)=lower(v_app.email) AND raw_app_meta_data->>'role'='driver') THEN
    RAISE EXCEPTION 'Driver account does not match application';
  END IF;
  -- Existing auth trigger may have created this driver's row. Never relink a different account.
  INSERT INTO public.drivers (name,email,phone,auth_user_id,status,availability_mode,is_available)
  VALUES (v_app.full_name,v_app.email,v_app.phone,p_auth_user_id,'offline','offline',false)
  ON CONFLICT (email) DO UPDATE SET name=excluded.name, phone=excluded.phone,
    status='offline',availability_mode='offline',is_available=false
  WHERE drivers.auth_user_id=excluded.auth_user_id AND drivers.current_assignment_id IS NULL
  RETURNING id INTO v_driver_id;
  IF v_driver_id IS NULL THEN RAISE EXCEPTION 'Existing driver conflict'; END IF;
  UPDATE public.driver_applications SET application_status='approved',driver_id=v_driver_id,
    generated_driver_code=p_generated_code,approved_by=p_approved_by,approved_at=now(),updated_at=now()
  WHERE id=p_application_id;
  INSERT INTO public.driver_monthly_stats (driver_id,month,year,completed_jobs,accepted_jobs,rejected_jobs,expired_jobs,acceptance_rate,average_response_time_seconds)
  VALUES (v_driver_id,extract(month from current_date),extract(year from current_date),0,0,0,0,100,0)
  ON CONFLICT (driver_id,month,year) DO NOTHING;
  RETURN json_build_object('success',true,'driver_id',v_driver_id,'driver_code',p_generated_code);
END $$;
REVOKE ALL ON FUNCTION public.approve_driver_application(uuid,uuid,text,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.approve_driver_application(uuid,uuid,text,text) TO service_role;

CREATE OR REPLACE FUNCTION public.reject_driver_application(p_application_id uuid,p_remarks text,p_rejected_by text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  IF (auth.jwt()->'app_metadata'->>'role') IS DISTINCT FROM 'officer' THEN RAISE EXCEPTION 'Officer access required' USING ERRCODE='42501'; END IF;
  IF nullif(btrim(p_remarks),'') IS NULL THEN RAISE EXCEPTION 'Rejection reason required'; END IF;
  UPDATE public.driver_applications SET application_status='rejected',rejection_remarks=btrim(p_remarks),
    approved_by=coalesce(auth.jwt()->>'email',auth.uid()::text),updated_at=now()
  WHERE id=p_application_id AND application_status='pending';
  IF NOT FOUND THEN RAISE EXCEPTION 'Application missing or already processed'; END IF;
END $$;
REVOKE ALL ON FUNCTION public.reject_driver_application(uuid,text,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.reject_driver_application(uuid,text,text) TO authenticated;
COMMIT;
