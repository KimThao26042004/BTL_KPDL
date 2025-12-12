from flask import Flask, jsonify, request
import joblib
import pyodbc
import numpy as np
from urllib.parse import unquote

app = Flask(__name__)

conn = pyodbc.connect('DRIVER={SQL Server};SERVER=LAPTOP-9QL4A2NM\KTHAO;DATABASE=db_KPDL1;Trusted_Connection=yes')
cursor = conn.cursor()

try:
    user_map = joblib.load('D:/IT/Nam4/BTL_KPDL/models/user_map.pkl')  # ánh xạ user_id -> index
    item_map = joblib.load('D:/IT/Nam4/BTL_KPDL/models/item_map.pkl')  # ánh xạ product_id -> index
    all_user_predicted_ratings = joblib.load('D:/IT/Nam4/BTL_KPDL/models/svd_model.pkl')  # Ma trận dự đoán ratings [user x item]
    cos_sim = joblib.load('D:/IT/Nam4/BTL_KPDL/models/models_cbf/cos_sim.pkl')  # Ma trận tương đồng cosine
    product_features = joblib.load('D:/IT/Nam4/BTL_KPDL/models/models_cbf/product_features.pkl')  # Đặc trưng sản phẩm
    product_idx = joblib.load('D:/IT/Nam4/BTL_KPDL/models/models_cbf/product_idx.pkl')  # Chỉ mục sản phẩm
    print("All models loaded successfully.")
except Exception as e:
    print(f"Error loading .pkl files: {e}")
    user_map = item_map = all_user_predicted_ratings = cos_sim = product_features = product_idx = None


# Hàm lấy thông tin sản phẩm bao gồm ảnh và tên category
def get_product_details(product_id):
    print(f"Checking product ID: {product_id}") 
    product_id = product_id.strip()  # Loại bỏ dấu cách thừa trước và sau
    product_id = unquote(product_id)  # Giải mã nếu có mã hóa URL

    cursor.execute("""
        SELECT p.Product_ID, c.Category_Name, pi.Image_URL
        FROM Products p
        INNER JOIN Categories c ON p.Category_ID = c.Category_ID
        LEFT JOIN Product_Images pi ON p.Product_ID = pi.Product_ID
        WHERE p.Product_ID = ?
    """, product_id)  # Truy vấn với product_id là chuỗi
    product_info = cursor.fetchone()
    
    if product_info:
        return {
            "product_id": product_info[0],
            "category_name": product_info[1],
            "image_url": product_info[2]
        }
    else:
        print(f"Product ID {product_id} not found in DB.")
        return None


# Hàm lấy top K sản phẩm dựa trên Collaborative Filtering (CF)
def get_top_k_recommendations(user_id, top_k=10):
    user_idx = user_map.get(user_id)  # Tìm chỉ mục của người dùng từ user_map
    if user_idx is None:
        return []  # Nếu không tìm thấy người dùng trong mapping

    # Lấy tất cả các dự đoán cho user này từ ma trận ratings
    user_ratings = all_user_predicted_ratings[user_idx, :]

    # Tạo danh sách các sản phẩm và đánh giá
    item_rating_list = list(zip(item_map.keys(), user_ratings))

    # Sắp xếp và lấy top K sản phẩm (dựa trên rating dự đoán)
    top_n = sorted(item_rating_list, key=lambda x: x[1], reverse=True)[:top_k]
    
    # Trả về danh sách top K sản phẩm gợi ý với các thông tin chi tiết
    recommended_items = []
    for item, rating in top_n:
        product_details = get_product_details(item)  # Lấy chi tiết sản phẩm từ cơ sở dữ liệu
        if product_details:
            recommended_items.append(product_details)
    
    return recommended_items


# Hàm lấy top K sản phẩm tương tự dựa trên Cosine Similarity (CBF)
def recommend_similar_products(product_id, top_n=10):
    # Truy vấn cơ sở dữ liệu để lấy thông tin sản phẩm từ product_id
    product_details = get_product_details(product_id)
    if not product_details:
        print(f"Product {product_id} not found in the database.")
        return []  # Nếu không tìm thấy sản phẩm, trả về danh sách trống
    
    # Tìm chỉ mục của sản phẩm trong ma trận cosine similarity
    try:
        product_idx = product_id.split('_')[1]  # Giả sử `product_id` có định dạng 'Product_123'
        product_idx = int(product_idx)  # Lấy chỉ mục tương ứng từ product_id
    except ValueError:
        print(f"Invalid product_id format: {product_id}")
        return []  # Nếu format sai, trả về danh sách trống
    
    # Kiểm tra xem chỉ mục sản phẩm có hợp lệ không
    if product_idx < 0 or product_idx >= len(cos_sim):
        print(f"Product ID {product_id} out of range in cos_sim matrix.")
        return []

    # Lấy ma trận tương đồng cosine của sản phẩm
    sim_scores = list(enumerate(cos_sim[product_idx]))  # Lấy ma trận tương đồng của sản phẩm
    
    # Sắp xếp các sản phẩm theo độ tương đồng và lấy top N
    sim_scores = sorted(sim_scores, key=lambda x: x[1], reverse=True)
    sim_scores = sim_scores[1:top_n + 1]  # Bỏ qua sản phẩm chính (sản phẩm đầu tiên)
    
    recommended_products = []
    # Lấy thông tin chi tiết cho các sản phẩm tương tự
    for idx, score in sim_scores:
        similar_product_id = f"Product_{idx}"  # Sử dụng chỉ mục để tạo `product_id`
        product_details = get_product_details(similar_product_id)  # Lấy chi tiết sản phẩm từ cơ sở dữ liệu
        
        if product_details:
            recommended_products.append(product_details)
    
    return recommended_products


@app.route('/get_product_recommendations', methods=['GET'])
def get_recommendations():
    # Lấy tham số từ query string
    user_id = request.args.get('user_id', type=str)  
    product_id = request.args.get('product_id', type=str) 
    top_k = request.args.get('top_k', default=10, type=int) 
    
    recommendations = {}

    if user_id:
        recommended_items = get_top_k_recommendations(user_id, top_k)
        recommendations['user_based'] = recommended_items

    if product_id:
        recommended_items = recommend_similar_products(product_id, top_k)
        recommendations['product_based'] = recommended_items

    return jsonify(recommendations)


if __name__ == '__main__':
    app.run(debug=True)
