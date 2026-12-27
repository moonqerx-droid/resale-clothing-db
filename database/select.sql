-- 1. активные объявления с продавцом, брендом и состоянием вещи
SELECT i.item_id, i.title, b.name AS бренд, i.size, i.price, c.name AS состояние_вещи, s.seller_name
FROM items i
JOIN sellers s ON s.seller_id = i.seller_id
LEFT JOIN brands b ON b.brand_id = i.brand_id
JOIN conditions c ON c.condition_id = i.condition_id
WHERE i.status = 'активно'
ORDER BY i.price;

-- 2. каталог вещей заданного бренда
SELECT i.title, i.size, i.price, i.status
FROM items i
JOIN brands b ON b.brand_id = i.brand_id
WHERE b.name = 'Levi''s'
ORDER BY i.price;

-- 3. количество товаров и средняя цена по категориям
SELECT c.name AS категория, COUNT(i.item_id) AS количество_вещей, ROUND(AVG(i.price), 2) AS средняя_цена
FROM categories c
LEFT JOIN items i ON i.category_id = c.category_id
GROUP BY c.category_id, c.name
ORDER BY количество_вещей DESC, c.name;

-- 4. Изменения цен по вещам и время с предыдущего изменения.
SELECT i.item_id, i.title, ph.changed_at, ph.old_price, ph.new_price,
       ph.new_price - ph.old_price AS изменение_цены,
       ph.changed_at - LAG(ph.changed_at) OVER (
           PARTITION BY ph.item_id
           ORDER BY ph.changed_at, ph.price_history_id
       ) AS время_с_прошлого_изменения
FROM price_history ph
JOIN items i ON i.item_id = ph.item_id
ORDER BY i.item_id, ph.changed_at, ph.price_history_id;

-- 5. Заказы покупателей с порядковым номером заказа у каждого покупателя.
SELECT b.buyer_id, b.full_name AS покупатель, o.order_id, o.order_date,
       o.total_amount, o.status,
       ROW_NUMBER() OVER (
           PARTITION BY b.buyer_id
           ORDER BY o.order_date, o.order_id
       ) AS номер_заказа_клиента
FROM orders o
JOIN buyers b ON b.buyer_id = o.buyer_id
ORDER BY b.buyer_id, номер_заказа_клиента;

-- 6. состав каждого заказа
SELECT o.order_id, i.title, oi.sale_price, s.seller_name
FROM order_items oi
JOIN orders o ON o.order_id = oi.order_id
JOIN items i ON i.item_id = oi.item_id
JOIN sellers s ON s.seller_id = i.seller_id
ORDER BY o.order_id, i.title;

-- 7. Заказы с оплатой и сумма покупок за вычетом возвращённых позиций
SELECT b.buyer_id, b.full_name,
       COUNT(DISTINCT o.order_id) AS количество_заказов,
       COALESCE(SUM(oi.sale_price), 0) AS сумма_покупок
FROM buyers b
LEFT JOIN orders o ON o.buyer_id = b.buyer_id
    AND o.status IN ('оплачен', 'отправлен', 'завершён')
LEFT JOIN order_items oi ON oi.order_id = o.order_id
    AND NOT EXISTS (
        SELECT 1
        FROM return_items ri
        JOIN returns r ON r.return_id = ri.return_id
        WHERE ri.order_item_id = oi.order_item_id AND r.status = 'возвращён'
    )
GROUP BY b.buyer_id, b.full_name
ORDER BY сумма_покупок DESC;

-- 8. продавцы с рейтингом выше среднего по отзывам
SELECT s.seller_id, s.seller_name, ROUND(AVG(r.rating), 2) AS средняя_оценка
FROM sellers s
JOIN reviews r ON r.seller_id = s.seller_id
GROUP BY s.seller_id, s.seller_name
HAVING AVG(r.rating) > (SELECT AVG(rating) FROM reviews)
ORDER BY средняя_оценка DESC;

-- 9. отзывы с покупателем, продавцом и заказом
SELECT r.review_id, o.order_id, buyer.full_name AS покупатель, seller.seller_name AS продавец, r.rating, r.comment, r.created_at
FROM reviews r
JOIN buyers buyer ON buyer.buyer_id = r.buyer_id
JOIN sellers seller ON seller.seller_id = r.seller_id
JOIN orders o ON o.order_id = r.order_id
ORDER BY r.created_at DESC;

-- 10. платежи, ожидающие оплаты или завершения
SELECT p.payment_id, p.order_id, b.full_name AS покупатель, p.amount, p.payment_method, p.status
FROM payments p
JOIN orders o ON o.order_id = p.order_id
JOIN buyers b ON b.buyer_id = o.buyer_id
WHERE p.status = 'ожидает'
ORDER BY p.payment_date;

-- 11. возвраты с перечислением возвращаемых вещей
SELECT r.return_id, r.return_date, r.status, r.reason, i.title, oi.sale_price
FROM returns r
JOIN return_items ri ON ri.return_id = r.return_id
JOIN order_items oi ON oi.order_item_id = ri.order_item_id
JOIN items i ON i.item_id = oi.item_id
ORDER BY r.return_date DESC;

-- 12. Вещи без бренда с категорией, продавцом и количеством фотографий.
SELECT i.item_id, i.title, c.name AS категория, s.seller_name,
       i.size, i.price, COUNT(p.photo_id) AS количество_фото
FROM items i
JOIN categories c ON c.category_id = i.category_id
JOIN sellers s ON s.seller_id = i.seller_id
LEFT JOIN item_photos p ON p.item_id = i.item_id
WHERE i.brand_id IS NULL
GROUP BY i.item_id, i.title, c.name, s.seller_name, i.size, i.price
ORDER BY i.price, i.item_id;

-- 13. вещи, цена которых ниже средней цены объявлений
SELECT item_id, title, price
FROM items
WHERE price < (SELECT AVG(price) FROM items)
ORDER BY price;

-- 14. Вещи с возвратами, число заявок и статус последней заявки по каждой вещи.
WITH заявки AS (
    SELECT i.item_id, i.title, r.status,
           COUNT(*) OVER (PARTITION BY i.item_id) AS число_заявок,
           ROW_NUMBER() OVER (
               PARTITION BY i.item_id
               ORDER BY r.return_date DESC, r.return_id DESC
           ) AS номер
    FROM items i
    JOIN order_items oi ON oi.item_id = i.item_id
    JOIN return_items ri ON ri.order_item_id = oi.order_item_id
    JOIN returns r ON r.return_id = ri.return_id
)
SELECT item_id, title, число_заявок, status AS последний_статус
FROM заявки
WHERE номер = 1
ORDER BY число_заявок DESC, item_id;

-- 15. Количество и сумма продаж по продавцам за вычетом возвращённых вещей.
SELECT s.seller_id, s.seller_name, COUNT(o.order_id) AS количество_продаж,
       COALESCE(SUM(CASE WHEN o.order_id IS NOT NULL THEN oi.sale_price ELSE 0 END), 0) AS сумма_продаж
FROM sellers s
LEFT JOIN items i ON i.seller_id = s.seller_id
LEFT JOIN order_items oi ON oi.item_id = i.item_id
LEFT JOIN orders o ON o.order_id = oi.order_id
    AND o.status IN ('оплачен', 'отправлен', 'завершён')
    AND NOT EXISTS (
        SELECT 1
        FROM return_items ri
        JOIN returns r ON r.return_id = ri.return_id
        WHERE ri.order_item_id = oi.order_item_id AND r.status = 'возвращён'
    )
GROUP BY s.seller_id, s.seller_name
ORDER BY количество_продаж DESC, сумма_продаж DESC;
