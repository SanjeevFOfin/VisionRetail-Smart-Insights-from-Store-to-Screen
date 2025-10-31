Create database Retail_sales;
Use Retail_sales;

# Small date conversions in datatypes in orders Table.
UPDATE orders
SET order_date = NULL WHERE order_date = '';
UPDATE orders
SET required_date = NULL WHERE required_date = '';
UPDATE orders
SET shipped_date = NULL WHERE shipped_date = '';
ALTER TABLE orders
MODIFY order_date DATE;
ALTER TABLE orders
MODIFY required_date DATE;
ALTER TABLE orders
MODIFY shipped_date DATE;

# performing integrity checks.
SHOW TABLES;
#Duplicate check
SELECT customer_id, COUNT(*) 
FROM customers 
GROUP BY customer_id 
HAVING COUNT(*) > 1;
SELECT product_id, COUNT(*) 
FROM products 
GROUP BY product_id 
HAVING COUNT(*) > 1;
SELECT order_id, COUNT(*) 
FROM orders 
GROUP BY order_id 
HAVING COUNT(*) > 1;
SELECT order_id, COUNT(*) 
FROM order_items 
GROUP BY order_id 
HAVING COUNT(*) > 1;
SELECT o.order_id, o.customer_id
FROM orders o
LEFT JOIN customers c ON o.customer_id = c.customer_id
WHERE c.customer_id IS NULL;
SELECT oi.order_id
FROM order_items oi
LEFT JOIN orders o ON oi.order_id = o.order_id
WHERE o.order_id IS NULL;
SELECT oi.product_id
FROM order_items oi
LEFT JOIN products p ON oi.product_id = p.product_id
WHERE p.product_id IS NULL;

# Primary and Foriegn key constraints
#1.orders table
ALTER TABLE orders
ADD PRIMARY KEY (order_id),
ADD CONSTRAINT fk_orders_customer
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
    ON UPDATE CASCADE
    ON DELETE SET NULL,
ADD CONSTRAINT fk_orders_store
    FOREIGN KEY (store_id) REFERENCES stores(store_id)
    ON UPDATE CASCADE
    ON DELETE SET NULL;
#2.Orders_items table
ALTER TABLE order_items
ADD PRIMARY KEY (order_id, item_id),
ADD CONSTRAINT fk_order_items_order
    FOREIGN KEY (order_id) REFERENCES orders(order_id)
    ON UPDATE CASCADE
    ON DELETE CASCADE,
ADD CONSTRAINT fk_order_items_product
    FOREIGN KEY (product_id) REFERENCES products(product_id)
    ON UPDATE CASCADE
    ON DELETE SET NULL;
#3.staffs table
ALTER TABLE staffs
ADD PRIMARY KEY (staff_id);
describe stores;

# Retail sales Insights
#1. Store-wise and Region-wise Sales Analysis
-- Total sales per store
SELECT s.store_id, s.store_name, SUM(oi.quantity * oi.list_price * (1 - oi.discount)) AS total_sales
FROM stores s
JOIN orders o ON s.store_id = o.store_id
JOIN order_items oi ON o.order_id = oi.order_id
GROUP BY s.store_id, s.store_name
ORDER BY total_sales DESC;

-- Total sales per region (state)
SELECT s.state, SUM(oi.quantity * oi.list_price * (1 - oi.discount)) AS total_sales
FROM stores s
JOIN orders o ON s.store_id = o.store_id
JOIN order_items oi ON o.order_id = oi.order_id
GROUP BY s.state
ORDER BY total_sales DESC;

#2. Product-wise Sales and Inventory Trends
-- Total quantity sold and revenue per product
SELECT p.product_id, p.product_name, SUM(oi.quantity) AS total_quantity_sold,
       SUM(oi.quantity * oi.list_price * (1 - oi.discount)) AS total_revenue
FROM products p
JOIN order_items oi ON p.product_id = oi.product_id
GROUP BY p.product_id, p.product_name
ORDER BY total_revenue DESC;

-- Current inventory per product across stores
SELECT p.product_id, p.product_name, SUM(s.quantity) AS total_stock
FROM products p
JOIN stocks s ON p.product_id = s.product_id
GROUP BY p.product_id, p.product_name
ORDER BY total_stock DESC;

#3. Staff Performance Reports
-- Total sales handled by each staff
SELECT st.staff_id, st.first_name, st.last_name,
       IFNULL(SUM(oi.quantity * oi.list_price * (1 - oi.discount)), 0) AS total_sales
FROM staffs st
LEFT JOIN orders o ON st.staff_id = o.staff_id
LEFT JOIN order_items oi ON o.order_id = oi.order_id
GROUP BY st.staff_id, st.first_name, st.last_name
ORDER BY total_sales DESC;# 0 represents no orders handled by those staffs

-- Total orders handled by each staff
SELECT st.staff_id, st.first_name, st.last_name,
       COUNT(DISTINCT o.order_id) AS total_orders
FROM staffs st
LEFT JOIN orders o ON st.staff_id = o.staff_id
GROUP BY st.staff_id, st.first_name, st.last_name
ORDER BY total_orders DESC;# 0 represents no orders handled by those staffs

#4. Customer Orders and Order Frequency
-- Total number of orders per customer
SELECT c.customer_id, c.first_name, c.last_name, COUNT(DISTINCT o.order_id) AS total_orders,
       SUM(oi.quantity * oi.list_price * (1 - oi.discount)) AS total_spent
FROM customers c
JOIN orders o ON c.customer_id = o.customer_id
JOIN order_items oi ON o.order_id = oi.order_id
GROUP BY c.customer_id, c.first_name, c.last_name
ORDER BY total_orders DESC;

-- Average order value per customer
SELECT c.customer_id, c.first_name, c.last_name,
       AVG(order_total) AS avg_order_value
FROM (
    SELECT o.customer_id, o.order_id, SUM(oi.quantity * oi.list_price * (1 - oi.discount)) AS order_total
    FROM orders o
    JOIN order_items oi ON o.order_id = oi.order_id
    GROUP BY o.order_id
) AS customer_orders
JOIN customers c ON customer_orders.customer_id = c.customer_id
GROUP BY c.customer_id, c.first_name, c.last_name
ORDER BY avg_order_value DESC;

#5. Revenue and Discount Analysis
-- Total revenue and average discount per product (discount in %)
SELECT 
    p.product_id, 
    p.product_name,
    SUM(oi.quantity * oi.list_price * (1 - oi.discount)) AS total_revenue,
    ROUND(AVG(oi.discount) * 100, 2) AS avg_discount_percent
FROM products p
JOIN order_items oi ON p.product_id = oi.product_id
GROUP BY p.product_id, p.product_name
ORDER BY total_revenue DESC;

-- Total revenue and total discount applied per store (discount in %)
SELECT 
    s.store_id, 
    s.store_name,
    SUM(oi.quantity * oi.list_price * (1 - oi.discount)) AS total_revenue,
    ROUND(SUM(oi.quantity * oi.list_price * oi.discount) / SUM(oi.quantity * oi.list_price) * 100, 2) AS total_discount_percent
FROM stores s
JOIN orders o ON s.store_id = o.store_id
JOIN order_items oi ON o.order_id = oi.order_id
GROUP BY s.store_id, s.store_name
ORDER BY total_revenue DESC;

#Creating Views
CREATE OR REPLACE VIEW view_master_report AS
SELECT 
    s.store_id,
    s.store_name,
    s.state AS store_state,
    st.staff_id,
    st.first_name AS staff_first_name,
    st.last_name AS staff_last_name,
    p.product_id,
    p.product_name,
    c.customer_id,
    c.first_name AS customer_first_name,
    c.last_name AS customer_last_name,
    o.order_id,
    o.order_date,
    o.required_date,
    o.shipped_date,
    oi.item_id,
    oi.quantity,
    oi.list_price,
    ROUND(oi.discount * 100, 2) AS discount_percent,
    (oi.quantity * oi.list_price * (1 - oi.discount)) AS revenue
FROM orders o
LEFT JOIN stores s ON o.store_id = s.store_id
LEFT JOIN staffs st ON o.staff_id = st.staff_id
LEFT JOIN customers c ON o.customer_id = c.customer_id
LEFT JOIN order_items oi ON o.order_id = oi.order_id
LEFT JOIN products p ON oi.product_id = p.product_id;

DESCRIBE view_master_report;

SELECT store_name, SUM(revenue) AS total_revenue
FROM view_master_report
GROUP BY store_name
ORDER BY total_revenue DESC;

SELECT staff_first_name, staff_last_name, SUM(revenue) AS total_sales
FROM view_master_report
GROUP BY staff_id
ORDER BY total_sales DESC;

SELECT product_name, SUM(quantity) AS total_units_sold, SUM(revenue) AS total_revenue
FROM view_master_report
GROUP BY product_id
ORDER BY total_revenue DESC;

SELECT customer_first_name, customer_last_name, COUNT(DISTINCT order_id) AS total_orders, SUM(revenue) AS total_spent
FROM view_master_report
GROUP BY customer_id
ORDER BY total_spent DESC;

SELECT * FROM view_master_report WHERE store_state = 'CA';

