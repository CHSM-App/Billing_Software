-- =============================================================================
-- Migration 084: uploaded-image URLs move from /uploads/... to /media/...
--
-- The files stay where they are (backend/uploads/<items|logo|store>). Only the
-- URL changes: on the Plesk host IIS answers any URL that matches a real file
-- on disk itself, with an empty 404, before web.config hands the request to
-- Node. "/uploads/..." is the folder's own path, so no stored image ever loaded.
-- "/media" is not a folder, so it always reaches Express (see server.js).
--
-- Only the prefix is rewritten; the file name and ?v= stamp are kept.
-- =============================================================================

UPDATE items
SET image_url = STUFF(image_url, 1, LEN('/uploads/'), '/media/')
WHERE image_url LIKE '/uploads/%'
GO

UPDATE businesses
SET logo_url = STUFF(logo_url, 1, LEN('/uploads/'), '/media/')
WHERE logo_url LIKE '/uploads/%'
GO

UPDATE businesses
SET store_payment_qr_url = STUFF(store_payment_qr_url, 1, LEN('/uploads/'), '/media/')
WHERE store_payment_qr_url LIKE '/uploads/%'
GO
