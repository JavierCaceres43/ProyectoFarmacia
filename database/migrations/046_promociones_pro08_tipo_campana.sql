USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 046: PRO-08 - Tipo de campaña libre.
--
-- Campana.tipo era NVARCHAR(40) sin restringir: se aceptaba
-- cualquier texto. Se agrega CHECK con un catalogo cerrado.
--
-- Valores permitidos:
--   Descuento  (campañas de descuentos; usado por datos existentes)
--   General    (campaña genérica; usado por pruebas del repo)
--   2x1
--   Combo
--
-- Los valores ya presentes en bases con datos válidos siguen
-- funcionando. Si una base antigua contiene tipos arbitrarios,
-- el CHECK no puede crearse sin revisar/normalizar esos datos.
-- No se cambia firma ni salida de procedimientos; no se edita
-- database/install.
-- ============================================================

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints
               WHERE name = N'CK_Campana_tipo' AND parent_object_id = OBJECT_ID(N'dbo.Campana'))
BEGIN
    ALTER TABLE dbo.Campana ADD CONSTRAINT CK_Campana_tipo
        CHECK (tipo IN (N'Descuento', N'General', N'2x1', N'Combo'));
END;
GO
