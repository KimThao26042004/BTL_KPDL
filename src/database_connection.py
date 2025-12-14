import pyodbc

server = 'LAPTOP-9QL4A2NM\KTHAO' 
database = 'db_KPDL1'  
username = 'LAPTOP-9QL4A2NM\KTHAO'  
password = ''  

conn = pyodbc.connect(
    'DRIVER={SQL Server};SERVER=LAPTOP-9QL4A2NM\KTHAO;DATABASE=db_KPDL1;Trusted_Connection=yes'
)

# Tạo con trỏ
cursor = conn.cursor()

# Kiểm tra kết nối (ví dụ: lấy danh sách sản phẩm)
cursor.execute("SELECT * FROM Products")
rows = cursor.fetchall()
for row in rows:
    print(row)
