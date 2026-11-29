-- ddl для создания базы данных проекта по концептуальной, логической и физической схемам
-- поддержку regexp регистрирует скрипт create_sqlite_db.py

CREATE TABLE IF NOT EXISTS buyers (
    buyer_id INTEGER PRIMARY KEY AUTOINCREMENT, -- уникальный идентификатор покупателя
    full_name VARCHAR(100) NOT NULL, -- имя и фамилия покупателя
    email VARCHAR(150) NOT NULL UNIQUE, -- уникальный адрес электронной почты
    phone VARCHAR(20), -- телефон в международном формате
    registered_at TIMESTAMP NOT NULL, -- дата и время регистрации
    CONSTRAINT chk_buyers_email
        CHECK (email REGEXP '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$'),
    CONSTRAINT chk_buyers_phone
        CHECK (phone IS NULL OR phone REGEXP '^\+?[1-9][0-9]{7,14}$')
);

CREATE TABLE IF NOT EXISTS sellers (
    seller_id INTEGER PRIMARY KEY AUTOINCREMENT, -- уникальный идентификатор продавца
    seller_name VARCHAR(100) NOT NULL, -- имя или отображаемое имя продавца
    email VARCHAR(150), -- электронная почта продавца
    phone VARCHAR(20), -- телефон продавца
    rating NUMERIC(3,2), -- средний рейтинг без ограничения диапазона
    CONSTRAINT chk_sellers_email
        CHECK (email IS NULL OR email REGEXP '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$'),
    CONSTRAINT chk_sellers_phone
        CHECK (phone IS NULL OR phone REGEXP '^\+?[1-9][0-9]{7,14}$')
);

CREATE TABLE IF NOT EXISTS brands (
    brand_id INTEGER PRIMARY KEY AUTOINCREMENT, -- уникальный идентификатор бренда
    name VARCHAR(100) NOT NULL, -- название бренда одежды
    country VARCHAR(100) -- страна происхождения бренда
);

CREATE TABLE IF NOT EXISTS categories (
    category_id INTEGER PRIMARY KEY AUTOINCREMENT, -- уникальный идентификатор категории
    parent_category_id INTEGER, -- родительская категория; у верхнего уровня значение NULL
    name VARCHAR(100) NOT NULL, -- название категории
    CONSTRAINT fk_categories_parent
        FOREIGN KEY (parent_category_id) REFERENCES categories (category_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_categories_not_own_parent
        CHECK (parent_category_id IS NULL OR parent_category_id <> category_id)
);

CREATE TABLE IF NOT EXISTS conditions (
    condition_id INTEGER PRIMARY KEY AUTOINCREMENT, -- уникальный идентификатор состояния
    name VARCHAR(50) NOT NULL, -- краткая оценка состояния вещи
    description TEXT -- подробное пояснение состояния
);

CREATE TABLE IF NOT EXISTS orders (
    order_id INTEGER PRIMARY KEY AUTOINCREMENT, -- уникальный идентификатор заказа
    buyer_id INTEGER NOT NULL, -- покупатель, оформивший заказ
    order_date TIMESTAMP NOT NULL, -- дата и время оформления заказа
    total_amount NUMERIC(10,2) NOT NULL CHECK (total_amount >= 0), -- итоговая сумма в рублях
    status VARCHAR(30) NOT NULL, -- текущее состояние заказа
    CONSTRAINT fk_orders_buyer
        FOREIGN KEY (buyer_id) REFERENCES buyers (buyer_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_orders_status
        CHECK (status IN ('pending', 'paid', 'shipped', 'completed', 'cancelled'))
);

CREATE TABLE IF NOT EXISTS items (
    item_id INTEGER PRIMARY KEY AUTOINCREMENT, -- уникальный идентификатор вещи
    seller_id INTEGER NOT NULL, -- продавец, разместивший вещь
    brand_id INTEGER, -- бренд; значение NULL, если он неизвестен
    category_id INTEGER NOT NULL, -- категория вещи
    condition_id INTEGER NOT NULL, -- состояние вещи
    title VARCHAR(150) NOT NULL, -- название объявления
    description TEXT, -- описание вещи
    size VARCHAR(20), -- размер одежды
    price NUMERIC(10,2) NOT NULL CHECK (price >= 0), -- текущая цена в рублях
    status VARCHAR(30) NOT NULL, -- состояние объявления
    CONSTRAINT fk_items_seller
        FOREIGN KEY (seller_id) REFERENCES sellers (seller_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_items_brand
        FOREIGN KEY (brand_id) REFERENCES brands (brand_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_items_category
        FOREIGN KEY (category_id) REFERENCES categories (category_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_items_condition
        FOREIGN KEY (condition_id) REFERENCES conditions (condition_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_items_size
        CHECK (size IS NULL OR size REGEXP '^(XXS|XS|S|M|L|XL|XXL|XXXL|ONE_SIZE|3[4-9]|[4-5][0-9]|60)$'),
    CONSTRAINT chk_items_status
        CHECK (status IN ('active', 'reserved', 'sold', 'archived'))
);

CREATE TABLE IF NOT EXISTS order_items (
    order_item_id INTEGER PRIMARY KEY AUTOINCREMENT, -- уникальный идентификатор позиции заказа
    order_id INTEGER NOT NULL, -- заказ
    item_id INTEGER NOT NULL UNIQUE, -- купленная вещь; её нельзя продать повторно
    sale_price NUMERIC(10,2) NOT NULL CHECK (sale_price >= 0), -- цена при покупке
    CONSTRAINT fk_order_items_order
        FOREIGN KEY (order_id) REFERENCES orders (order_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_order_items_item
        FOREIGN KEY (item_id) REFERENCES items (item_id)
        ON UPDATE CASCADE ON DELETE RESTRICT
);

CREATE TABLE IF NOT EXISTS payments (
    payment_id INTEGER PRIMARY KEY AUTOINCREMENT, -- уникальный идентификатор платежа
    order_id INTEGER NOT NULL, -- оплачиваемый заказ
    amount NUMERIC(10,2) NOT NULL CHECK (amount >= 0), -- сумма платежа
    payment_date TIMESTAMP NOT NULL, -- дата и время платежа
    payment_method VARCHAR(40) NOT NULL, -- способ оплаты
    status VARCHAR(30) NOT NULL, -- состояние платежа
    CONSTRAINT fk_payments_order
        FOREIGN KEY (order_id) REFERENCES orders (order_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_payments_method
        CHECK (payment_method IN ('card', 'sbp', 'cash')),
    CONSTRAINT chk_payments_status
        CHECK (status IN ('pending', 'succeeded', 'failed', 'refunded'))
);

CREATE TABLE IF NOT EXISTS returns (
    return_id INTEGER PRIMARY KEY AUTOINCREMENT, -- уникальный идентификатор возврата
    order_id INTEGER NOT NULL, -- заказ, по которому оформлен возврат
    return_date TIMESTAMP NOT NULL, -- дата и время заявки
    reason TEXT, -- причина возврата
    status VARCHAR(30) NOT NULL, -- состояние возврата
    CONSTRAINT fk_returns_order
        FOREIGN KEY (order_id) REFERENCES orders (order_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_returns_status
        CHECK (status IN ('requested', 'approved', 'rejected', 'received', 'refunded'))
);

CREATE TABLE IF NOT EXISTS reviews (
    review_id INTEGER PRIMARY KEY AUTOINCREMENT, -- уникальный идентификатор отзыва
    buyer_id INTEGER NOT NULL, -- покупатель, оставивший отзыв
    seller_id INTEGER NOT NULL, -- продавец, которого оценивают
    order_id INTEGER NOT NULL, -- заказ, связанный с отзывом
    rating SMALLINT NOT NULL CHECK (rating BETWEEN 1 AND 5), -- оценка по пятибалльной шкале
    comment TEXT, -- текст отзыва
    created_at TIMESTAMP NOT NULL, -- дата и время публикации
    CONSTRAINT fk_reviews_buyer
        FOREIGN KEY (buyer_id) REFERENCES buyers (buyer_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_reviews_seller
        FOREIGN KEY (seller_id) REFERENCES sellers (seller_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_reviews_order
        FOREIGN KEY (order_id) REFERENCES orders (order_id)
        ON UPDATE CASCADE ON DELETE RESTRICT
);

CREATE TABLE IF NOT EXISTS item_photos (
    photo_id INTEGER PRIMARY KEY AUTOINCREMENT, -- уникальный идентификатор фотографии
    item_id INTEGER NOT NULL, -- вещь, к которой относится фотография
    photo_url TEXT NOT NULL, -- ссылка на фотографию
    is_main BOOLEAN NOT NULL DEFAULT 0 CHECK (is_main IN (0, 1)), -- главная фотография
    CONSTRAINT fk_item_photos_item
        FOREIGN KEY (item_id) REFERENCES items (item_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_item_photos_url
        CHECK (photo_url REGEXP '^https?://[^[:space:]]+$')
);

CREATE TABLE IF NOT EXISTS return_items (
    return_item_id INTEGER PRIMARY KEY AUTOINCREMENT, -- уникальный идентификатор позиции возврата
    return_id INTEGER NOT NULL, -- заявка на возврат
    order_item_id INTEGER NOT NULL, -- возвращаемая позиция заказа
    CONSTRAINT fk_return_items_return
        FOREIGN KEY (return_id) REFERENCES returns (return_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_return_items_order_item
        FOREIGN KEY (order_item_id) REFERENCES order_items (order_item_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_return_items_return_order_item UNIQUE (return_id, order_item_id)
);

CREATE TABLE IF NOT EXISTS price_history (
    price_history_id INTEGER PRIMARY KEY AUTOINCREMENT, -- уникальный идентификатор изменения цены
    item_id INTEGER NOT NULL, -- вещь, цена которой изменилась
    old_price NUMERIC(10,2) NOT NULL CHECK (old_price >= 0), -- цена до изменения
    new_price NUMERIC(10,2) NOT NULL CHECK (new_price >= 0), -- новая цена
    changed_at TIMESTAMP NOT NULL, -- дата и время изменения цены
    CONSTRAINT fk_price_history_item
        FOREIGN KEY (item_id) REFERENCES items (item_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_price_history_changed CHECK (old_price <> new_price)
);
