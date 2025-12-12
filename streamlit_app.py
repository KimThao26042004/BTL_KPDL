import streamlit as st
import requests

# Địa chỉ API Flask
api_url = 'http://127.0.0.1:5000/get_product_recommendations'

st.title('Gợi ý sản phẩm')

option = st.selectbox(
    'Chọn phương thức gợi ý sản phẩm',
    ['Gợi ý theo user', 'Gợi ý theo sản phẩm']
)

# Gửi yêu cầu và hiển thị kết quả gợi ý
if option == 'Gợi ý theo user':
    user_id = st.text_input('Nhập ID người dùng:')
    top_k = st.slider('Số lượng sản phẩm gợi ý', 1, 20, 10)
    
    if user_id:
        try:
            response = requests.get(f'{api_url}?user_id={user_id}&top_k={top_k}')
            response.raise_for_status()  # Kiểm tra nếu có lỗi trong yêu cầu
            recommendations = response.json()

            st.write("Top sản phẩm gợi ý theo người dùng (Collaborative Filtering):")
            if 'user_based' in recommendations and recommendations['user_based']:
                cols = st.columns(5)
                for i, product in enumerate(recommendations['user_based']):
                    with cols[i % 5]:
                        st.image(product['image_url'], width=200)
                        st.markdown(f"<div style='text-align: center;'><b>{product['product_id']}</b></div>", unsafe_allow_html=True)
                        st.markdown(f"<div style='text-align: center;'><i>{product['category_name']}</i></div>", unsafe_allow_html=True)
            else:
                st.write("Không có sản phẩm gợi ý từ API.")
        except requests.exceptions.RequestException as e:
            st.write(f"Error when calling API: {e}")
        except Exception as e:
            st.write(f"Unexpected error: {e}")

elif option == 'Gợi ý theo sản phẩm':
    product_id = st.text_input('Nhập ID sản phẩm:')
    top_k = st.slider('Số lượng sản phẩm gợi ý', 1, 20, 10)

    if product_id:
        try:
            response = requests.get(f'{api_url}?product_id={product_id}&top_k={top_k}')
            response.raise_for_status()  # Kiểm tra nếu có lỗi trong yêu cầu
            recommendations = response.json()
            
            st.write("Top sản phẩm gợi ý theo sản phẩm (Content-Based Filtering):")
            if 'product_based' in recommendations and recommendations['product_based']:
                cols = st.columns(5)
                for i, product in enumerate(recommendations['product_based']):
                    with cols[i % 5]:
                        st.image(product['image_url'], width=200)
                        st.markdown(f"<div style='text-align: center;'><b>{product['product_id']}</b></div>", unsafe_allow_html=True)
                        st.markdown(f"<div style='text-align: center;'><i>{product['category_name']}</i></div>", unsafe_allow_html=True)
            else:
                st.write("Không có sản phẩm gợi ý từ API.")
        except requests.exceptions.RequestException as e:
            st.write(f"Error when calling API: {e}")
        except Exception as e:
            st.write(f"Unexpected error: {e}")
