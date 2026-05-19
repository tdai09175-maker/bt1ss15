CREATE DATABASE social_network;
USE social_network;

-- 1. TẠO BẢNG
CREATE TABLE users (
    user_id INT PRIMARY KEY AUTO_INCREMENT,
    username VARCHAR(50) UNIQUE NOT NULL,
    password VARCHAR(255) NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE posts (
    post_id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT NOT NULL,
    content TEXT,
    like_count INT DEFAULT 0,
    comment_count INT DEFAULT 0,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (user_id)
        REFERENCES users(user_id)
);

CREATE TABLE comments (
    comment_id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT NOT NULL,
    post_id INT NOT NULL,
    content TEXT,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (user_id)
        REFERENCES users(user_id),

    FOREIGN KEY (post_id)
        REFERENCES posts(post_id)
);

CREATE TABLE likes (
    like_id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT NOT NULL,
    post_id INT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    UNIQUE(user_id, post_id),

    FOREIGN KEY (user_id)
        REFERENCES users(user_id),

    FOREIGN KEY (post_id)
        REFERENCES posts(post_id)
);

CREATE TABLE friends (
    friend_relation_id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT NOT NULL,
    friend_id INT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (user_id)
        REFERENCES users(user_id),

    FOREIGN KEY (friend_id)
        REFERENCES users(user_id)
);

ALTER TABLE posts
ADD FULLTEXT(content);

INSERT INTO users(username, password, email)
VALUES
('nghia', '123456', 'nghia@gmail.com'),
('an', '123456', 'an@gmail.com'),
('binh', '123456', 'binh@gmail.com');

INSERT INTO posts(user_id, content)
VALUES
(1, 'Xin chao moi nguoi'),
(2, 'Hom nay troi dep'),
(3, 'Toi dang hoc MySQL');

INSERT INTO likes(user_id, post_id)
VALUES
(1, 2),
(2, 1);

INSERT INTO comments(user_id, post_id, content)
VALUES
(3, 1, 'Bai viet hay'),
(1, 3, 'Co gang hoc tot');

INSERT INTO friends(user_id, friend_id)
VALUES
(1, 2);

-- CHỨC NĂNG 1: VIEW HỒ SƠ

CREATE VIEW view_user_info AS
SELECT
    user_id,
    username,
    email,
    created_at
FROM users;

-- CHỨC NĂNG 2: ĐĂNG KÝ TÀI KHOẢN
DELIMITER //

CREATE PROCEDURE sp_add_user(
    IN p_username VARCHAR(50),
    IN p_password VARCHAR(255),
    IN p_email VARCHAR(100)
)
BEGIN

    DECLARE v_count INT;

    -- kiểm tra username
    SELECT COUNT(*)
    INTO v_count
    FROM users
    WHERE username = p_username;

    IF v_count > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Username da ton tai';
    END IF;

    -- kiểm tra email
    SELECT COUNT(*)
    INTO v_count
    FROM users
    WHERE email = p_email;

    IF v_count > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Email da ton tai';
    END IF;

    -- thêm user
    INSERT INTO users(username, password, email)
    VALUES(p_username, p_password, p_email);

END //

DELIMITER ;

-- CHỨC NĂNG 3: TỰ ĐỘNG ĐẾM TƯƠNG TÁC
DELIMITER //

CREATE TRIGGER tg_after_like_insert
AFTER INSERT ON likes
FOR EACH ROW
BEGIN

    UPDATE posts
    SET like_count = like_count + 1
    WHERE post_id = NEW.post_id;

END //

CREATE TRIGGER tg_after_like_delete
AFTER DELETE ON likes
FOR EACH ROW
BEGIN

    UPDATE posts
    SET like_count =
        CASE
            WHEN like_count > 0 THEN like_count - 1
            ELSE 0
        END
    WHERE post_id = OLD.post_id;

END //

CREATE TRIGGER tg_after_comment_insert
AFTER INSERT ON comments
FOR EACH ROW
BEGIN

    UPDATE posts
    SET comment_count = comment_count + 1
    WHERE post_id = NEW.post_id;

END //

CREATE TRIGGER tg_after_comment_delete
AFTER DELETE ON comments
FOR EACH ROW
BEGIN

    UPDATE posts
    SET comment_count =
        CASE
            WHEN comment_count > 0 THEN comment_count - 1
            ELSE 0
        END
    WHERE post_id = OLD.post_id;

END //

DELIMITER ;

-- CHỨC NĂNG 4: THỐNG KÊ HOẠT ĐỘNG
DELIMITER //

CREATE PROCEDURE sp_user_activity_report()
BEGIN

    SELECT
        u.user_id,
        u.username,

        COUNT(DISTINCT p.post_id) AS total_posts,
        COUNT(DISTINCT l.like_id) AS total_likes,
        COUNT(DISTINCT c.comment_id) AS total_comments

    FROM users u

    LEFT JOIN posts p
        ON u.user_id = p.user_id

    LEFT JOIN likes l
        ON u.user_id = l.user_id

    LEFT JOIN comments c
        ON u.user_id = c.user_id

    GROUP BY u.user_id, u.username;

END //

DELIMITER ;

-- CHỨC NĂNG 5: XÓA TÀI KHOẢN TOÀN VẸN
DELIMITER //

CREATE PROCEDURE sp_delete_user(
    IN p_user_id INT
)
BEGIN

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
    END;

    START TRANSACTION;

    DELETE FROM likes
    WHERE user_id = p_user_id
       OR post_id IN (
            SELECT post_id
            FROM posts
            WHERE user_id = p_user_id
       );

    DELETE FROM comments
    WHERE user_id = p_user_id
       OR post_id IN (
            SELECT post_id
            FROM posts
            WHERE user_id = p_user_id
       );

    DELETE FROM friends
    WHERE user_id = p_user_id
       OR friend_id = p_user_id;

    DELETE FROM posts
    WHERE user_id = p_user_id;

    DELETE FROM users
    WHERE user_id = p_user_id;

    COMMIT;

END //

DELIMITER ;

-- CHỨC NĂNG 6: KIỂM SOÁT KẾT BẠN
DELIMITER //

CREATE TRIGGER tg_before_friend_insert
BEFORE INSERT ON friends
FOR EACH ROW
BEGIN

    DECLARE v_count INT;

    IF NEW.user_id = NEW.friend_id THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Khong the ket ban voi chinh minh';
    END IF;

    SELECT COUNT(*)
    INTO v_count
    FROM friends
    WHERE user_id = NEW.user_id
      AND friend_id = NEW.friend_id;

    IF v_count > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Da ton tai loi moi ket ban';
    END IF;

    SELECT COUNT(*)
    INTO v_count
    FROM friends
    WHERE user_id = NEW.friend_id
      AND friend_id = NEW.user_id;

    IF v_count > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Da ton tai loi moi nguoc chieu';
    END IF;

END //

DELIMITER ;

-- CHỨC NĂNG MỞ RỘNG: AUDIT LOG
CREATE TABLE post_logs (
    log_id INT PRIMARY KEY AUTO_INCREMENT,
    post_id INT,
    post_content TEXT,
    deleted_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

DELIMITER //

CREATE TRIGGER tg_after_post_delete
AFTER DELETE ON posts
FOR EACH ROW
BEGIN

    INSERT INTO post_logs(post_id, post_content)
    VALUES(OLD.post_id, OLD.content);

END //

DELIMITER ;