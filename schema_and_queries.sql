-- ============================================================================
-- SQL & Relational Database Practice Script
-- Covers: DDL, Constraints, Foreign Keys, JOINs, Aggregations, CTEs,
--         Window Functions, Views, Transactions, and Indexing
-- ============================================================================

-- 1. SCHEMA CREATION (DDL)
CREATE TABLE users (
    user_id INT PRIMARY KEY AUTO_INCREMENT,
    full_name VARCHAR(100) NOT NULL,
    email VARCHAR(150) NOT NULL UNIQUE,
    city VARCHAR(80),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE products (
    product_id INT PRIMARY KEY AUTO_INCREMENT,
    product_name VARCHAR(120) NOT NULL,
    category VARCHAR(60) NOT NULL,
    unit_price DECIMAL(10, 2) NOT NULL CHECK (unit_price > 0),
    stock_qty INT NOT NULL DEFAULT 0 CHECK (stock_qty >= 0)
);

CREATE TABLE orders (
    order_id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT NOT NULL,
    order_status VARCHAR(30) NOT NULL DEFAULT 'PENDING',
    order_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_orders_user
        FOREIGN KEY (user_id) REFERENCES users(user_id)
        ON DELETE CASCADE
);

CREATE TABLE order_items (
    order_item_id INT PRIMARY KEY AUTO_INCREMENT,
    order_id INT NOT NULL,
    product_id INT NOT NULL,
    quantity INT NOT NULL CHECK (quantity > 0),
    unit_price_at_order DECIMAL(10, 2) NOT NULL CHECK (unit_price_at_order > 0),
    CONSTRAINT fk_items_order
        FOREIGN KEY (order_id) REFERENCES orders(order_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_items_product
        FOREIGN KEY (product_id) REFERENCES products(product_id)
);

CREATE TABLE payments (
    payment_id INT PRIMARY KEY AUTO_INCREMENT,
    order_id INT NOT NULL,
    amount DECIMAL(10, 2) NOT NULL CHECK (amount > 0),
    payment_method VARCHAR(30) NOT NULL,
    payment_status VARCHAR(20) NOT NULL DEFAULT 'COMPLETED',
    paid_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_payments_order
        FOREIGN KEY (order_id) REFERENCES orders(order_id)
);

-- 2. INDEXING FOR QUERY PERFORMANCE
CREATE INDEX idx_orders_user_date ON orders(user_id, order_date);
CREATE INDEX idx_order_items_order ON order_items(order_id);
CREATE INDEX idx_products_category ON products(category);

-- 3. SAMPLE DATA INSERTION (DML)
INSERT INTO users (full_name, email, city) VALUES
    ('Aarav Sharma', 'aarav.sharma@example.com', 'Bengaluru'),
    ('Priya Verma', 'priya.verma@example.com', 'Pune'),
    ('Rohan Mehta', 'rohan.mehta@example.com', 'Hyderabad'),
    ('Neha Kapoor', 'neha.kapoor@example.com', 'Chennai');

INSERT INTO products (product_name, category, unit_price, stock_qty) VALUES
    ('Mechanical Keyboard', 'Electronics', 4500.00, 25),
    ('USB-C Hub', 'Electronics', 1800.00, 40),
    ('Ergonomic Mouse', 'Electronics', 1200.00, 50),
    ('Standing Desk Mat', 'Office', 950.00, 30),
    ('Noise Cancelling Headset', 'Audio', 6500.00, 15);

INSERT INTO orders (user_id, order_status, order_date) VALUES
    (1, 'COMPLETED', '2026-10-05 10:15:00'),
    (1, 'COMPLETED', '2026-11-12 14:30:00'),
    (2, 'COMPLETED', '2026-10-18 09:45:00'),
    (3, 'CANCELLED', '2026-11-02 16:20:00');

INSERT INTO order_items (order_id, product_id, quantity, unit_price_at_order) VALUES
    (1, 1, 1, 4500.00),
    (1, 3, 1, 1200.00),
    (2, 2, 2, 1800.00),
    (3, 5, 1, 6500.00),
    (3, 4, 1, 950.00),
    (4, 1, 1, 4500.00);

INSERT INTO payments (order_id, amount, payment_method, payment_status, paid_at) VALUES
    (1, 5700.00, 'UPI', 'COMPLETED', '2026-10-05 10:16:00'),
    (2, 3600.00, 'CARD', 'COMPLETED', '2026-11-12 14:31:00'),
    (3, 7450.00, 'NET_BANKING', 'COMPLETED', '2026-10-18 09:46:00');

-- 4. JOINS & AGGREGATIONS (Order summary per user)
SELECT
    u.user_id,
    u.full_name,
    u.city,
    COUNT(DISTINCT o.order_id) AS total_orders,
    COALESCE(SUM(oi.quantity * oi.unit_price_at_order), 0) AS gross_order_value
FROM users u
LEFT JOIN orders o
    ON u.user_id = o.user_id AND o.order_status <> 'CANCELLED'
LEFT JOIN order_items oi
    ON o.order_id = oi.order_id
GROUP BY u.user_id, u.full_name, u.city
ORDER BY gross_order_value DESC;

-- 5. GROUP BY WITH HAVING (High-value categories)
SELECT
    p.category,
    SUM(oi.quantity) AS total_units_sold,
    SUM(oi.quantity * oi.unit_price_at_order) AS category_revenue
FROM order_items oi
JOIN products p
    ON oi.product_id = p.product_id
JOIN orders o
    ON oi.order_id = o.order_id
WHERE o.order_status = 'COMPLETED'
GROUP BY p.category
HAVING SUM(oi.quantity * oi.unit_price_at_order) >= 3000.00
ORDER BY category_revenue DESC;

-- 6. COMMON TABLE EXPRESSION (CTE) & WINDOW FUNCTION (Top spender per city)
WITH user_spend AS (
    SELECT
        u.user_id,
        u.full_name,
        u.city,
        SUM(p.amount) AS total_paid
    FROM users u
    JOIN orders o ON u.user_id = o.user_id
    JOIN payments p ON o.order_id = p.order_id
    WHERE p.payment_status = 'COMPLETED'
    GROUP BY u.user_id, u.full_name, u.city
),
ranked_users AS (
    SELECT
        user_id,
        full_name,
        city,
        total_paid,
        DENSE_RANK() OVER (PARTITION BY city ORDER BY total_paid DESC) AS city_rank
    FROM user_spend
)
SELECT
    city,
    full_name,
    total_paid,
    city_rank
FROM ranked_users
WHERE city_rank = 1;

-- 7. SUBQUERY (Products priced above overall average price)
SELECT
    product_id,
    product_name,
    category,
    unit_price
FROM products
WHERE unit_price > (
    SELECT AVG(unit_price) FROM products
)
ORDER BY unit_price DESC;

-- 8. REPORTING VIEW
CREATE OR REPLACE VIEW vw_completed_order_summary AS
SELECT
    o.order_id,
    u.full_name AS customer_name,
    o.order_date,
    COUNT(oi.order_item_id) AS line_items,
    SUM(oi.quantity * oi.unit_price_at_order) AS order_total
FROM orders o
JOIN users u ON o.user_id = u.user_id
JOIN order_items oi ON o.order_id = oi.order_id
WHERE o.order_status = 'COMPLETED'
GROUP BY o.order_id, u.full_name, o.order_date;

-- 9. TRANSACTIONAL UPDATE EXAMPLE (Atomic stock deduction & order status update)
START TRANSACTION;

UPDATE products
SET stock_qty = stock_qty - 1
WHERE product_id = 3 AND stock_qty >= 1;

UPDATE orders
SET order_status = 'SHIPPED'
WHERE order_id = 1 AND order_status = 'COMPLETED';

COMMIT;
