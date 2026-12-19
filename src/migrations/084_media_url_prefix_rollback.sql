-- Puts migration 084's URLs back on /uploads/. Roll the code back too, or no
-- image will resolve.
UPDATE items
SET image_url = STUFF(image_url, 1, LEN('/media/'), '/uploads/')
WHERE image_url LIKE '/media/%'
GO

UPDATE businesses
SET logo_url = STUFF(logo_url, 1, LEN('/media/'), '/uploads/')
WHERE logo_url LIKE '/media/%'
GO

UPDATE businesses
SET store_payment_qr_url = STUFF(store_payment_qr_url, 1, LEN('/media/'), '/uploads/')
WHERE store_payment_qr_url LIKE '/media/%'
GO
