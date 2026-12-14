-- DOCU FACIL V66
-- Adiciona o módulo de Estatutos à tabela comercial.
-- O preço fica por definir pelo Super Administrador; não activa descarga gratuita.

ALTER TABLE public.document_prices
  DROP CONSTRAINT IF EXISTS document_prices_document_type_check;

ALTER TABLE public.document_prices
  ADD CONSTRAINT document_prices_document_type_check
  CHECK (document_type IN (
    'cv',
    'cover_letter',
    'requirement',
    'honor_commitment',
    'declaration',
    'contract',
    'statute'
  ));

INSERT INTO public.document_prices
  (document_type, price_mzn, is_free)
VALUES
  ('statute', 0, FALSE)
ON CONFLICT (document_type) DO NOTHING;

-- Confirma as categorias e preços registados.
SELECT document_type, price_mzn, is_free
FROM public.document_prices
ORDER BY document_type;
