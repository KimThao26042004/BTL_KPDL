USE master;
GO

IF EXISTS (SELECT 1 FROM sys.databases WHERE name = 'db_KPDL1')
BEGIN
    ALTER DATABASE db_KPDL1 SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE db_KPDL1;
END
GO

CREATE DATABASE db_KPDL1;
GO

USE db_KPDL1;
GO

--Tạo bảng
CREATE TABLE Customers (
    Customer_ID NVARCHAR(255) PRIMARY KEY,
	HoTen        NVARCHAR(120) NULL,
    ngaySinh     DATE           NULL
               CONSTRAINT ck_kh_ns CHECK (
                 ngaySinh <= CAST(SYSDATETIME() AS DATE) AND
                 ngaySinh >= DATEADD(YEAR,-120, CAST(SYSDATETIME() AS DATE))
               ),
	GioiTinh NVARCHAR(10),
	Email NVARCHAR(255),
    SoDienThoai  NVARCHAR(20)  NULL,
    UNIQUE(Customer_ID)
);
GO

CREATE TABLE Categories (
    Category_ID INT PRIMARY KEY IDENTITY,
    Category_Name VARCHAR(255)
);
GO

CREATE TABLE Products (
    Product_ID NVARCHAR(255) PRIMARY KEY,
	Category NVARCHAR(255),
    Avg_Revenue DECIMAL(10, 2),
    Avg_Units DECIMAL(10, 2),
    Avg_Clicks DECIMAL(10, 2),
    Avg_Impressions DECIMAL(10, 2),
    Avg_AdCTR DECIMAL(10, 2),
    Avg_AdCPC DECIMAL(10, 2),
    UNIQUE(Product_ID),
	Category_ID INT,
	FOREIGN KEY (Category_ID) REFERENCES Categories(Category_ID)
);
GO

CREATE TABLE Product_Images (
    Image_ID INT PRIMARY KEY IDENTITY,
    Product_ID NVARCHAR(255),
    Image_URL NVARCHAR(255),
    FOREIGN KEY (Product_ID) REFERENCES Products(Product_ID)
);
GO

CREATE TABLE Transactions (
    Transaction_ID INT IDENTITY(1,1) PRIMARY KEY,
    Customer_ID NVARCHAR(255),
    Product_ID NVARCHAR(255),
    Revenue DECIMAL(10, 2),
    Units_Sold INT,
    Transaction_Date DATE,
    FOREIGN KEY (Customer_ID) REFERENCES Customers(Customer_ID),
    FOREIGN KEY (Product_ID) REFERENCES Products(Product_ID)
);
GO

-- Thay đổi độ dài của cột Revenue
ALTER TABLE dbo.Transactions
ALTER COLUMN Revenue DECIMAL(18, 2);
GO


CREATE TABLE Product_Interactions (
    Interaction_ID INT PRIMARY KEY IDENTITY,
    Customer_ID NVARCHAR(255),
    Product_ID NVARCHAR(255),
    Clicks INT,
    Impressions INT,
    Ad_CTR DECIMAL(5, 2),
    Ad_CPC DECIMAL(5, 2),
    FOREIGN KEY (Customer_ID) REFERENCES Customers(Customer_ID),
    FOREIGN KEY (Product_ID) REFERENCES Products(Product_ID)
);
GO

-- Tạo bảng product_idx với mối quan hệ giữa Product_ID và chỉ mục (index)
CREATE TABLE product_idx (
    product_idx INT PRIMARY KEY,  -- Chỉ mục của sản phẩm
    product_id NVARCHAR(255) UNIQUE  -- Mã sản phẩm (Product_ID)
);
GO

--Chèn dữ liệu Categories
INSERT INTO Categories (Category_Name)
VALUES
    ('Electronics'),
    ('Home Appliances'),
    ('Toys'),
    ('Clothing'),
    ('Books');
GO

--Import data table product bằng product_features.csv

-- Cập nhật Category_ID cho bảng Products
UPDATE p
SET p.Category_ID = c.Category_ID
FROM Products p
INNER JOIN Categories c
    ON p.Category = c.Category_Name;
GO

-- Tạo bảng tạm Staging_Customers để chứa dữ liệu từ file CSV
CREATE TABLE dbo.Staging_Customers (
    Customer_ID NVARCHAR(255),
    HoTen NVARCHAR(120) NULL,
    GioiTinh NVARCHAR(10) NULL,
    ngaySinh DATE NULL,
    Email NVARCHAR(255) NULL,
    SoDienThoai NVARCHAR(20) NULL
);
GO

-- Chèn dữ liệu vào bảng Customers, bỏ qua các Customer_ID trùng lặp
INSERT INTO dbo.Customers (Customer_ID, HoTen, GioiTinh, ngaySinh, Email, SoDienThoai)
SELECT 
    Customer_ID,  -- Customer_ID từ bảng Staging_Customers
    HoTen, 
    GioiTinh, 
    ngaySinh, 
    Email, 
    SoDienThoai
FROM ( 
    SELECT DISTINCT Customer_ID, HoTen, GioiTinh, ngaySinh, Email, SoDienThoai
    FROM dbo.Staging_Customers  -- Tên bảng tạm chứa dữ liệu từ file CSV
) AS NewCustomers
WHERE NOT EXISTS (
    -- Kiểm tra xem Customer_ID đã tồn tại trong bảng Customers chưa
    SELECT 1 
    FROM dbo.Customers c 
    WHERE c.Customer_ID = NewCustomers.Customer_ID
);
GO

-- Cập nhật bảng Customers với các giá trị ngẫu nhiên
UPDATE dbo.Customers
SET 
    HoTen = CONCAT('User ', Customer_ID),  -- Tạo tên khách hàng: User1, User2, ...
    GioiTinh = CASE WHEN ABS(CHECKSUM(NEWID())) % 2 = 0 THEN 'NAM' ELSE 'NU' END,  -- Giới tính ngẫu nhiên
    ngaySinh = DATEFROMPARTS(1990 + (ABS(CHECKSUM(NEWID())) % 20), 1, 1),  -- Ngày sinh ngẫu nhiên từ năm 1990 đến 2010
    Email = CONCAT('user', Customer_ID, '@mail.com'),  -- Email ngẫu nhiên: user1@mail.com, user2@mail.com, ...
    SoDienThoai = CONCAT('09', RIGHT('00000000' + CAST(ABS(CHECKSUM(NEWID())) % 100000000 AS VARCHAR(8)), 8))  -- Số điện thoại ngẫu nhiên
WHERE Customer_ID LIKE 'Customer%';  -- Cập nhật các customer_id có dạng 'Customer_xxxx'
GO

--Import data table Produc_Interactions bằng csv gốc

-- Tạo bảng tạm Staging_Transactions để chứa dữ liệu từ file CSV
CREATE TABLE dbo.Staging_Transactions (
    Customer_ID NVARCHAR(255),   -- Customer_ID từ file CSV
    Product_ID NVARCHAR(255),    -- Product_ID từ file CSV
    Revenue DECIMAL(10, 2),      -- Revenue từ file CSV
    Units_Sold INT,              -- Units_Sold từ file CSV
    Transaction_Date DATE,       -- Transaction_Date từ file CSV
    Discount_Applied DECIMAL(5, 2), -- Discount_Applied từ file CSV
    Clicks INT,                  -- Clicks từ file CSV
    Impressions INT,             -- Impressions từ file CSV
    Category NVARCHAR(255),      -- Category từ file CSV
    Region NVARCHAR(255),        -- Region từ file CSV
    Ad_CTR DECIMAL(5, 2),        -- Ad_CTR từ file CSV
    Ad_CPC DECIMAL(5, 2),        -- Ad_CPC từ file CSV
    Year INT,                    -- Year từ file CSV
    Month INT,                   -- Month từ file CSV
    Day INT,                     -- Day từ file CSV
    Revenue_log DECIMAL(10, 2),  -- Revenue_log từ file CSV
    Units_Sold_Scaled DECIMAL(10, 2) -- Units_Sold_Scaled từ file CSV
);
GO

-- Chèn dữ liệu vào bảng Transactions, bỏ qua các Customer_ID không hợp lệ
INSERT INTO dbo.Transactions (Customer_ID, Product_ID, Revenue, Units_Sold, Transaction_Date)
SELECT 
    Customer_ID, 
    Product_ID, 
    Revenue, 
    Units_Sold, 
    Transaction_Date
FROM dbo.Staging_Transactions 
WHERE Customer_ID IN (SELECT Customer_ID FROM dbo.Customers)  -- Chỉ chèn nếu Customer_ID tồn tại trong bảng Customers
AND Product_ID IN (SELECT Product_ID FROM dbo.Products);      -- Chỉ chèn nếu Product_ID tồn tại trong bảng Products
GO

--Tạo bảng tạm Staging_Product_Images
CREATE TABLE Staging_Product_Images (
    Category NVARCHAR(255),
    Product_ID NVARCHAR(255),
    Image_URL NVARCHAR(255)
);
GO

--Chèn dữ liệu vào bảng tạm Staging_Product_Images
INSERT INTO Staging_Product_Images (Category, Product_ID, Image_URL)
SELECT 
    p.Category, 
    p.Product_ID,
    CASE 
        WHEN p.Category = 'Electronics' THEN 'D:\IT\Nam4\BTL_KPDL\images\electronics.jpg'
        WHEN p.Category = 'Clothing' THEN 'D:\IT\Nam4\BTL_KPDL\images\clothing.jpg'
        WHEN p.Category = 'Books' THEN 'D:\IT\Nam4\BTL_KPDL\images\books.jpg'
        WHEN p.Category = 'Home Appliances' THEN 'D:\IT\Nam4\BTL_KPDL\images\home_appliances.jpg'
        WHEN p.Category = 'Toys' THEN 'D:\IT\Nam4\BTL_KPDL\images\toys.jpg'
        ELSE 'D:\IT\Nam4\BTL_KPDL\images\default.jpg'  -- Sử dụng ảnh mặc định nếu không có category
    END AS Image_URL
FROM dbo.Products p;
GO

--Cập nhật vào bảng Product_Images 
INSERT INTO dbo.Product_Images (Product_ID, Image_URL)
SELECT 
    spi.Product_ID,
    spi.Image_URL
FROM dbo.Staging_Product_Images spi
JOIN dbo.Products p ON p.Product_ID = spi.Product_ID;
GO

-- Chèn dữ liệu ánh xạ từ bảng Products
INSERT INTO product_idx (product_idx, product_id)
SELECT ROW_NUMBER() OVER (ORDER BY Product_ID) - 1 AS product_idx, Product_ID
FROM Products;
GO

DROP TABLE dbo.Staging_Product_Images;
GO

DROP TABLE dbo.Staging_Customers;
GO

DROP TABLE dbo.Staging_Transactions;
GO

UPDATE Products
SET Product_Name = pf.Product_Name, 
    Image_URL = pf.Image_URL
FROM Products p
INNER JOIN product_features pf ON p.Product_ID = pf.Product_ID;
GO


-----------------------------------------------------------------------------------------------------------------------------------

IF EXISTS (SELECT 1 FROM product_idx WHERE product_id = 'Product_109')
BEGIN
    PRINT 'Product_100 exists in product_idx';
END
ELSE
BEGIN
    PRINT 'Product_100 does not exist in product_idx';
END

SELECT * FROM dbo.Products WHERE product_id = 'Product_632';
SELECT * FROM Products WHERE Product_ID = 'Product_760';
SELECT * FROM dbo.Products WHERE product_id = 'Product_194';
SELECT * FROM dbo.Products WHERE product_id = 'Product_613';
SELECT * FROM dbo.Products WHERE product_id = 'Product_470';
SELECT * FROM dbo.Products WHERE product_id = 'Product_461';
SELECT * FROM dbo.Products WHERE product_id = 'Product_70';
SELECT * FROM dbo.Products WHERE product_id = 'Product_205';
SELECT * FROM dbo.Products WHERE product_id = 'Product_999';

SELECT * FROM dbo.Products WHERE product_id = 'Product_100';

SELECT Product_ID FROM Products;

SP_COLUMNS 'Products';

SELECT COLUMN_NAME, DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME = 'Products'




WITH Product_100 AS (
    SELECT
        p.Product_ID,
        p.Avg_Revenue,
        p.Avg_Units,
        p.Avg_Clicks,
        p.Avg_Impressions,
        p.Avg_AdCTR,
        p.Avg_AdCPC
    FROM Products p
    WHERE p.Product_ID = 'Product_100'
),
Product_Similarity AS (
    SELECT
        p.Product_ID,
        p.Avg_Revenue,
        p.Avg_Units,
        p.Avg_Clicks,
        p.Avg_Impressions,
        p.Avg_AdCTR,
        p.Avg_AdCPC,
        -- Tính độ tương đồng giữa Product_100 và các sản phẩm khác
        ABS(p.Avg_Revenue - (SELECT Avg_Revenue FROM Product_100)) AS Revenue_Difference,
        ABS(p.Avg_Units - (SELECT Avg_Units FROM Product_100)) AS Units_Difference,
        ABS(p.Avg_Clicks - (SELECT Avg_Clicks FROM Product_100)) AS Clicks_Difference,
        ABS(p.Avg_Impressions - (SELECT Avg_Impressions FROM Product_100)) AS Impressions_Difference,
        ABS(p.Avg_AdCTR - (SELECT Avg_AdCTR FROM Product_100)) AS AdCTR_Difference,
        ABS(p.Avg_AdCPC - (SELECT Avg_AdCPC FROM Product_100)) AS AdCPC_Difference
    FROM Products p
    WHERE p.Product_ID != 'Product_100'
)
-- Tính tổng sự khác biệt của các thuộc tính (hoặc bạn có thể tính theo cách khác, chẳng hạn như tính bình quân các sự khác biệt)
SELECT TOP 10
    ps.Product_ID,
    (ps.Revenue_Difference + ps.Units_Difference + ps.Clicks_Difference +
     ps.Impressions_Difference + ps.AdCTR_Difference + ps.AdCPC_Difference) AS Total_Difference
FROM Product_Similarity ps
ORDER BY Total_Difference ASC;  -- Sắp xếp theo độ tương đồng (tương đồng cao có tổng sự khác biệt thấp)
