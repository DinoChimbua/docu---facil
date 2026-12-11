-- DOCU FACIL V60 — preços por documento e registo seguro de direitos de download
-- Execute no Supabase > SQL Editor. Não activa cobranças automaticamente.

CREATE TABLE IF NOT EXISTS public.document_prices (
  document_type text PRIMARY KEY CHECK (document_type IN ('cv','cover_letter','requirement','honor_commitment','declaration')),
  price_mzn numeric(12,2) NOT NULL DEFAULT 0 CHECK (price_mzn >= 0),
  is_free boolean NOT NULL DEFAULT false,
  updated_by uuid REFERENCES auth.users(id),
  updated_at timestamptz NOT NULL DEFAULT now()
);

INSERT INTO public.document_prices (document_type, price_mzn, is_free) VALUES
 ('cv',0,false),('cover_letter',0,false),('requirement',0,false),('honor_commitment',0,false),('declaration',0,false)
ON CONFLICT (document_type) DO NOTHING;

ALTER TABLE public.document_prices ENABLE ROW LEVEL SECURITY;
GRANT SELECT ON public.document_prices TO authenticated;
GRANT INSERT, UPDATE, DELETE ON public.document_prices TO authenticated;
DROP POLICY IF EXISTS "Authenticated users read document prices" ON public.document_prices;
CREATE POLICY "Authenticated users read document prices" ON public.document_prices FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "Super admins manage document prices" ON public.document_prices;
CREATE POLICY "Super admins manage document prices" ON public.document_prices FOR ALL TO authenticated
USING (EXISTS (SELECT 1 FROM public.profiles p WHERE p.id=auth.uid() AND p.role='super_admin'))
WITH CHECK (EXISTS (SELECT 1 FROM public.profiles p WHERE p.id=auth.uid() AND p.role='super_admin'));

-- Cada direito corresponde a um hash de conteúdo (versão exacta), não ao documento inteiro.
-- Apenas backend/service_role deve inserir registos depois de confirmar o pagamento.
CREATE TABLE IF NOT EXISTS public.document_download_entitlements (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
 document_id uuid NOT NULL REFERENCES public.documents(id) ON DELETE CASCADE,
 content_hash text NOT NULL,
 document_type text NOT NULL,
 payment_id uuid,
 granted_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(user_id, document_id, content_hash)
);
ALTER TABLE public.document_download_entitlements ENABLE ROW LEVEL SECURITY;
GRANT SELECT ON public.document_download_entitlements TO authenticated;
DROP POLICY IF EXISTS "Users read own download entitlements" ON public.document_download_entitlements;
CREATE POLICY "Users read own download entitlements" ON public.document_download_entitlements FOR SELECT TO authenticated USING (user_id=auth.uid());
REVOKE INSERT, UPDATE, DELETE ON public.document_download_entitlements FROM anon, authenticated;
GRANT ALL ON public.document_download_entitlements TO service_role;

-- Modelos de declaração são guardados na tabela documents com document_type='declaration'.
-- Não é necessária tabela adicional para os seus conteúdos.
