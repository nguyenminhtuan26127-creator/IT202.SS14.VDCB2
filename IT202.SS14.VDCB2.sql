USE RikkeiClinicDB;

-- =============================================
-- PHẦN A: PHÂN TÍCH
-- =============================================

-- Vi phạm tính ATOMICITY (Nguyên tử) trong ACID.
-- Vì bước 1 (giải phóng giường cũ) chạy xong và được lưu luôn,
-- nhưng bước 2 (gán giường mới) chưa kịp chạy do sự cố →
-- bệnh nhân bị "mất tích": không có giường nào cả.
-- Một giao dịch phải là "tất cả hoặc không có gì" — ở đây chỉ chạy được một nửa.

DROP PROCEDURE IF EXISTS TransferBed;

DELIMITER //

CREATE PROCEDURE TransferBed(
    IN p_patient_id INT,
    IN p_new_bed_id INT
)
BEGIN
    -- Khai báo biến kiểm tra
    DECLARE v_current_bed   INT     DEFAULT 0;
    DECLARE v_bed_occupied  INT     DEFAULT 0;

    -- Nếu có bất kỳ lỗi nào xảy ra → tự động hoàn tác toàn bộ
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Loi: Chuyen giuong that bai. Du lieu da duoc hoan tac ve trang thai ban dau.';
    END;

    -- Kiểm tra bệnh nhân có đang nằm giường nào không
    SELECT COUNT(*) INTO v_current_bed
      FROM Beds
     WHERE patient_id = p_patient_id;

    IF v_current_bed = 0 THEN
        SIGNAL SQLSTATE '45001'
            SET MESSAGE_TEXT = 'Loi: Benh nhan nay hien khong dang nam giuong nao.';
    END IF;

    -- Kiểm tra giường mới có đang trống không
    SELECT COUNT(*) INTO v_bed_occupied
      FROM Beds
     WHERE bed_id = p_new_bed_id AND patient_id IS NOT NULL;

    IF v_bed_occupied > 0 THEN
        SIGNAL SQLSTATE '45002'
            SET MESSAGE_TEXT = 'Loi: Giuong moi dang co nguoi nam, khong the chuyen vao.';
    END IF;

    -- Bắt đầu giao dịch — 2 bước dưới phải thành công cùng nhau
    START TRANSACTION;

        -- Bước 1: Giải phóng giường cũ (set về trống)
        UPDATE Beds
           SET patient_id = NULL
         WHERE patient_id = p_patient_id;

        -- Bước 2: Gán bệnh nhân vào giường mới
        UPDATE Beds
           SET patient_id = p_patient_id
         WHERE bed_id = p_new_bed_id;

    -- Cả 2 bước thành công → xác nhận lưu vào database
    COMMIT;

    SELECT CONCAT('Chuyen giuong thanh cong! Benh nhan ID = ', p_patient_id,
                  ' da duoc chuyen sang giuong ID = ', p_new_bed_id) AS result;
END //

DELIMITER ;

SELECT * FROM Beds;

CALL TransferBed(1, 201);
SELECT * FROM Beds

CALL TransferBed(1, 301);

CALL TransferBed(99, 201);