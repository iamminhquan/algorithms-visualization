-- =============================================================================
-- Algorithms Visualization - Script tạo toàn bộ CSDL PostgreSQL + dữ liệu mẫu
--
-- Cách chạy:
--   psql "$DATABASE_URL" -f db/script/init.sql
--
-- CẢNH BÁO: khối DROP TABLE bên dưới sẽ xoá toàn bộ bảng hiện có.
-- Nếu đang trỏ vào database có dữ liệu thật, hãy comment khối DROP lại.
-- =============================================================================

SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;

BEGIN;

-- -----------------------------------------------------------------------------
-- 1. Xoá bảng cũ (theo thứ tự phụ thuộc ngược)
-- -----------------------------------------------------------------------------
DROP TABLE IF EXISTS submission_answer_options CASCADE;
DROP TABLE IF EXISTS submission_answers CASCADE;
DROP TABLE IF EXISTS submissions CASCADE;
DROP TABLE IF EXISTS exam_questions CASCADE;
DROP TABLE IF EXISTS exams CASCADE;
DROP TABLE IF EXISTS question_answer_keys CASCADE;
DROP TABLE IF EXISTS question_options CASCADE;
DROP TABLE IF EXISTS questions CASCADE;
DROP TABLE IF EXISTS class_import_jobs CASCADE;
DROP TABLE IF EXISTS class_members CASCADE;
DROP TABLE IF EXISTS classes CASCADE;
DROP TABLE IF EXISTS algorithm_source_codes CASCADE;
DROP TABLE IF EXISTS algorithm_complexities CASCADE;
DROP TABLE IF EXISTS runs CASCADE;
DROP TABLE IF EXISTS algorithms CASCADE;
DROP TABLE IF EXISTS categories CASCADE;
DROP TABLE IF EXISTS verifications CASCADE;
DROP TABLE IF EXISTS accounts CASCADE;
DROP TABLE IF EXISTS sessions CASCADE;
DROP TABLE IF EXISTS users CASCADE;

-- -----------------------------------------------------------------------------
-- 2. Bảng xác thực (Better Auth)
-- -----------------------------------------------------------------------------
CREATE TABLE users (
  id text PRIMARY KEY,
  name text NOT NULL,
  email text NOT NULL,
  email_verified boolean NOT NULL DEFAULT false,
  image text,
  role text NOT NULL DEFAULT 'student',
  is_locked boolean NOT NULL DEFAULT false,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT users_email_unique UNIQUE (email),
  CONSTRAINT users_role_valid CHECK (role IN ('admin', 'teacher', 'student'))
);

CREATE TABLE sessions (
  id text PRIMARY KEY,
  user_id text NOT NULL REFERENCES users (id) ON DELETE CASCADE,
  token text NOT NULL,
  expires_at timestamp with time zone NOT NULL,
  ip_address text,
  user_agent text,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT sessions_token_unique UNIQUE (token)
);

CREATE TABLE accounts (
  id text PRIMARY KEY,
  user_id text NOT NULL REFERENCES users (id) ON DELETE CASCADE,
  account_id text NOT NULL,
  provider_id text NOT NULL,
  access_token text,
  refresh_token text,
  id_token text,
  access_token_expires_at timestamp with time zone,
  refresh_token_expires_at timestamp with time zone,
  scope text,
  password text,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_at timestamp with time zone NOT NULL DEFAULT now()
);

CREATE TABLE verifications (
  id text PRIMARY KEY,
  identifier text NOT NULL,
  value text NOT NULL,
  expires_at timestamp with time zone NOT NULL,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_at timestamp with time zone NOT NULL DEFAULT now()
);

CREATE INDEX sessions_user_id_idx ON sessions USING btree (user_id);
CREATE INDEX accounts_user_id_idx ON accounts USING btree (user_id);
CREATE INDEX verifications_identifier_idx ON verifications USING btree (identifier);

-- -----------------------------------------------------------------------------
-- 3. Danh mục & thuật toán
-- -----------------------------------------------------------------------------
CREATE TABLE categories (
  id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name text NOT NULL,
  slug text NOT NULL,
  description text,
  sort_order integer NOT NULL DEFAULT 0,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT categories_name_unique UNIQUE (name),
  CONSTRAINT categories_slug_unique UNIQUE (slug),
  CONSTRAINT categories_slug_format CHECK (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$')
);

CREATE TABLE algorithms (
  id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  category_id integer NOT NULL REFERENCES categories (id) ON DELETE RESTRICT,
  key text NOT NULL,
  name text NOT NULL,
  slug text NOT NULL,
  description text,
  time_complexity text,
  space_complexity text,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT algorithms_key_unique UNIQUE (key),
  CONSTRAINT algorithms_name_unique UNIQUE (name),
  CONSTRAINT algorithms_slug_unique UNIQUE (slug),
  CONSTRAINT algorithms_key_format CHECK (key ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  CONSTRAINT algorithms_slug_format CHECK (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$')
);

CREATE TABLE runs (
  id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  algorithm_id integer NOT NULL REFERENCES algorithms (id) ON DELETE CASCADE,
  input jsonb NOT NULL,
  input_size integer NOT NULL,
  step_count integer,
  duration_ms integer,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT runs_input_size_non_negative CHECK (input_size >= 0)
);

CREATE TABLE algorithm_complexities (
  id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  algorithm_id integer NOT NULL REFERENCES algorithms (id) ON DELETE CASCADE,
  best_time text NOT NULL,
  average_time text NOT NULL,
  worst_time text NOT NULL,
  space text NOT NULL,
  is_stable boolean,
  requires_sorted boolean,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT algorithm_complexities_algorithm_id_unique UNIQUE (algorithm_id)
);

CREATE TABLE algorithm_source_codes (
  id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  algorithm_id integer NOT NULL REFERENCES algorithms (id) ON DELETE CASCADE,
  kind text NOT NULL,
  language text NOT NULL DEFAULT '',
  lines jsonb NOT NULL,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT algorithm_source_codes_algorithm_kind_language_unique
    UNIQUE (algorithm_id, kind, language),
  CONSTRAINT algorithm_source_codes_kind_valid
    CHECK (kind IN ('pseudocode', 'source')),
  CONSTRAINT algorithm_source_codes_language_matches_kind
    CHECK (
      (kind = 'pseudocode' AND language = '')
      OR (kind = 'source' AND language <> '')
    )
);

CREATE INDEX algorithms_category_id_idx ON algorithms USING btree (category_id);
CREATE INDEX runs_algorithm_id_idx ON runs USING btree (algorithm_id);

-- -----------------------------------------------------------------------------
-- 4. Lớp học, câu hỏi, đề thi & bài nộp
-- -----------------------------------------------------------------------------
CREATE TABLE classes (
  id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name text NOT NULL,
  code text NOT NULL,
  min_size integer NOT NULL DEFAULT 0,
  max_size integer NOT NULL,
  owner_id text NOT NULL REFERENCES users (id) ON DELETE RESTRICT,
  status text NOT NULL DEFAULT 'active',
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT classes_code_unique UNIQUE (code),
  CONSTRAINT classes_code_format CHECK (code ~ '^[A-Z0-9]{6,8}$'),
  CONSTRAINT classes_name_not_empty CHECK (length(trim(name)) > 0),
  CONSTRAINT classes_size_valid
    CHECK (min_size >= 0 AND max_size > 0 AND min_size <= max_size),
  CONSTRAINT classes_status_valid CHECK (status IN ('active', 'archived'))
);

CREATE TABLE class_members (
  id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  class_id integer NOT NULL REFERENCES classes (id) ON DELETE CASCADE,
  user_id text NOT NULL REFERENCES users (id) ON DELETE CASCADE,
  join_method text NOT NULL,
  student_code text,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT class_members_class_id_user_id_unique UNIQUE (class_id, user_id),
  CONSTRAINT class_members_join_method_valid
    CHECK (join_method IN ('code', 'excel_import')),
  CONSTRAINT class_members_student_code_not_empty
    CHECK (student_code IS NULL OR length(trim(student_code)) > 0)
);

CREATE TABLE class_import_jobs (
  id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  class_id integer NOT NULL REFERENCES classes (id) ON DELETE CASCADE,
  uploaded_by text NOT NULL REFERENCES users (id) ON DELETE RESTRICT,
  file_name text NOT NULL,
  status text NOT NULL DEFAULT 'pending',
  total_rows integer NOT NULL DEFAULT 0,
  success_rows integer NOT NULL DEFAULT 0,
  failed_rows integer NOT NULL DEFAULT 0,
  error_details jsonb NOT NULL DEFAULT '[]'::jsonb,
  finished_at timestamp with time zone,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT class_import_jobs_status_valid
    CHECK (status IN ('pending', 'processing', 'done', 'failed')),
  CONSTRAINT class_import_jobs_counts_valid
    CHECK (
      total_rows >= 0
      AND success_rows >= 0
      AND failed_rows >= 0
      AND success_rows + failed_rows <= total_rows
    )
);

CREATE TABLE questions (
  id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  created_by text NOT NULL REFERENCES users (id) ON DELETE RESTRICT,
  type text NOT NULL,
  content text NOT NULL,
  allow_multiple boolean NOT NULL DEFAULT false,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT questions_type_valid
    CHECK (type IN ('multiple_choice', 'fill_blank', 'final_answer')),
  CONSTRAINT questions_content_not_empty CHECK (length(trim(content)) > 0)
);

CREATE TABLE question_options (
  id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  question_id integer NOT NULL REFERENCES questions (id) ON DELETE CASCADE,
  content text NOT NULL,
  is_correct boolean NOT NULL DEFAULT false,
  position integer NOT NULL,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT question_options_question_id_position_unique
    UNIQUE (question_id, position),
  CONSTRAINT question_options_content_not_empty
    CHECK (length(trim(content)) > 0),
  CONSTRAINT question_options_position_non_negative CHECK (position >= 0)
);

CREATE TABLE question_answer_keys (
  id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  question_id integer NOT NULL REFERENCES questions (id) ON DELETE CASCADE,
  blank_index integer NOT NULL DEFAULT 1,
  accepted_value text NOT NULL,
  match_mode text NOT NULL DEFAULT 'exact',
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT question_answer_keys_blank_index_positive CHECK (blank_index >= 1),
  CONSTRAINT question_answer_keys_accepted_value_not_empty
    CHECK (length(trim(accepted_value)) > 0),
  CONSTRAINT question_answer_keys_match_mode_valid
    CHECK (match_mode IN ('exact', 'case_insensitive', 'numeric'))
);

CREATE TABLE exams (
  id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  class_id integer NOT NULL REFERENCES classes (id) ON DELETE RESTRICT,
  created_by text NOT NULL REFERENCES users (id) ON DELETE RESTRICT,
  title text NOT NULL,
  description text,
  status text NOT NULL DEFAULT 'draft',
  deadline timestamp with time zone,
  published_at timestamp with time zone,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT exams_title_not_empty CHECK (length(trim(title)) > 0),
  CONSTRAINT exams_status_valid CHECK (status IN ('draft', 'published', 'closed'))
);

CREATE TABLE exam_questions (
  id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  exam_id integer NOT NULL REFERENCES exams (id) ON DELETE CASCADE,
  question_id integer NOT NULL REFERENCES questions (id) ON DELETE RESTRICT,
  points numeric(5, 2) NOT NULL DEFAULT 1,
  position integer NOT NULL,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT exam_questions_exam_id_question_id_unique
    UNIQUE (exam_id, question_id),
  CONSTRAINT exam_questions_exam_id_position_unique
    UNIQUE (exam_id, position),
  CONSTRAINT exam_questions_points_positive CHECK (points > 0),
  CONSTRAINT exam_questions_position_non_negative CHECK (position >= 0)
);

CREATE TABLE submissions (
  id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  exam_id integer NOT NULL REFERENCES exams (id) ON DELETE RESTRICT,
  student_id text NOT NULL REFERENCES users (id) ON DELETE RESTRICT,
  status text NOT NULL DEFAULT 'in_progress',
  started_at timestamp with time zone NOT NULL DEFAULT now(),
  submitted_at timestamp with time zone,
  score numeric(6, 2),
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT submissions_exam_id_student_id_unique UNIQUE (exam_id, student_id),
  CONSTRAINT submissions_status_valid
    CHECK (status IN ('in_progress', 'submitted')),
  CONSTRAINT submissions_score_non_negative CHECK (score IS NULL OR score >= 0)
);

CREATE TABLE submission_answers (
  id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  submission_id integer NOT NULL REFERENCES submissions (id) ON DELETE CASCADE,
  exam_question_id integer NOT NULL REFERENCES exam_questions (id) ON DELETE RESTRICT,
  text_value text,
  blank_values jsonb,
  is_correct boolean,
  score numeric(6, 2),
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT submission_answers_submission_id_exam_question_id_unique
    UNIQUE (submission_id, exam_question_id),
  CONSTRAINT submission_answers_score_non_negative
    CHECK (score IS NULL OR score >= 0)
);

CREATE TABLE submission_answer_options (
  submission_answer_id integer NOT NULL
    REFERENCES submission_answers (id) ON DELETE CASCADE,
  option_id integer NOT NULL
    REFERENCES question_options (id) ON DELETE RESTRICT,
  CONSTRAINT submission_answer_options_pk
    PRIMARY KEY (submission_answer_id, option_id)
);

CREATE INDEX classes_owner_id_idx ON classes USING btree (owner_id);
CREATE UNIQUE INDEX class_members_class_id_student_code_unique
  ON class_members USING btree (class_id, student_code)
  WHERE student_code IS NOT NULL;
CREATE INDEX class_members_user_id_idx ON class_members USING btree (user_id);
CREATE INDEX class_import_jobs_class_id_created_at_idx
  ON class_import_jobs USING btree (class_id, created_at);
CREATE INDEX questions_created_by_idx ON questions USING btree (created_by);
CREATE UNIQUE INDEX question_answer_keys_question_blank_value_unique
  ON question_answer_keys USING btree (question_id, blank_index, lower(accepted_value));
CREATE INDEX exams_class_id_status_idx ON exams USING btree (class_id, status);
CREATE INDEX exams_created_by_idx ON exams USING btree (created_by);
CREATE INDEX exam_questions_question_id_idx ON exam_questions USING btree (question_id);
CREATE INDEX submissions_exam_id_status_idx ON submissions USING btree (exam_id, status);
CREATE INDEX submissions_student_id_status_idx ON submissions USING btree (student_id, status);
CREATE INDEX submission_answers_exam_question_id_idx
  ON submission_answers USING btree (exam_question_id);
CREATE INDEX submission_answer_options_option_id_idx
  ON submission_answer_options USING btree (option_id);

-- =============================================================================
-- 5. DỮ LIỆU MẪU
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 5.1. Người dùng & tài khoản đăng nhập
--   admin@example.com     / Admin@123
--   giaovien@example.com  / Teacher@123
--   sv01..sv03@example.com / Student@123
-- -----------------------------------------------------------------------------
INSERT INTO users (id, name, email, email_verified, role, is_locked)
OVERRIDING SYSTEM VALUE
VALUES
  ('00000000-0000-0000-0000-000000000001', 'Quản trị viên', 'admin@example.com', true, 'admin', false),
  ('00000000-0000-0000-0000-000000000002', 'Nguyễn Thị Giáo', 'giaovien@example.com', true, 'teacher', false),
  ('00000000-0000-0000-0000-000000000003', 'Nguyễn Văn An', 'sv01@example.com', true, 'student', false),
  ('00000000-0000-0000-0000-000000000004', 'Trần Thị Bình', 'sv02@example.com', true, 'student', false),
  ('00000000-0000-0000-0000-000000000005', 'Lê Hoàng Cường', 'sv03@example.com', true, 'student', false);

INSERT INTO accounts (id, user_id, account_id, provider_id, password)
VALUES
  (
    '10000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000001',
    'credential',
    '6ffdddbd01cfde28c5d6231af8f60fd3:1477804e81e077881ec3ca5bc12ef6d965e0c13db111239e120845f602948f5368a7fa050a2a44c64cf6041ea394c6debde3819db5cbdb432930bae6e9d6115e'
  ),
  (
    '10000000-0000-0000-0000-000000000002',
    '00000000-0000-0000-0000-000000000002',
    '00000000-0000-0000-0000-000000000002',
    'credential',
    'f63132cba43e2dd8f0fe7bc5dbffa1ec:2110e51d7b29739fb6f040358ab5f99d5f9ff33f9aff6d1a13639dbce20d8a6c90767a8355e8a32fbfa3f33be942b19283ef0a29302a761a49ca5e8c770204ff'
  ),
  (
    '10000000-0000-0000-0000-000000000003',
    '00000000-0000-0000-0000-000000000003',
    '00000000-0000-0000-0000-000000000003',
    'credential',
    '9ef2ab2239f0b282fd7a0cbe17660360:60268f556df6d37b07025e0f1d1c6223bbae377e18e7656d2a407014b5d5026c7a85eb1d4826e4c1d054688a13ee4c26d39d6df37b7d7e55985db12912f9753a'
  ),
  (
    '10000000-0000-0000-0000-000000000004',
    '00000000-0000-0000-0000-000000000004',
    '00000000-0000-0000-0000-000000000004',
    'credential',
    '9ef2ab2239f0b282fd7a0cbe17660360:60268f556df6d37b07025e0f1d1c6223bbae377e18e7656d2a407014b5d5026c7a85eb1d4826e4c1d054688a13ee4c26d39d6df37b7d7e55985db12912f9753a'
  ),
  (
    '10000000-0000-0000-0000-000000000005',
    '00000000-0000-0000-0000-000000000005',
    '00000000-0000-0000-0000-000000000005',
    'credential',
    '9ef2ab2239f0b282fd7a0cbe17660360:60268f556df6d37b07025e0f1d1c6223bbae377e18e7656d2a407014b5d5026c7a85eb1d4826e4c1d054688a13ee4c26d39d6df37b7d7e55985db12912f9753a'
  );

-- -----------------------------------------------------------------------------
-- 5.2. Danh mục thuật toán
-- -----------------------------------------------------------------------------
INSERT INTO categories (id, name, slug, description, sort_order)
OVERRIDING SYSTEM VALUE
VALUES
  (
    1,
    'Thuật toán sắp xếp',
    'sorting',
    'Xem các thuật toán sắp xếp chạy từng bước: so sánh, hoán đổi và đặt phần tử vào đúng vị trí.',
    0
  ),
  (
    2,
    'Thuật toán tìm kiếm',
    'searching',
    'Theo dõi tìm kiếm tuyến tính và nhị phân truy tìm giá trị mục tiêu qua từng phép so sánh.',
    1
  ),
  (
    3,
    'Cấu trúc dữ liệu',
    'data-structures',
    'Mô phỏng tương tác cách danh sách liên kết, stack, queue và array lưu trữ và sắp xếp lại dữ liệu.',
    2
  ),
  (
    4,
    'Khái niệm cốt lõi',
    'core-concepts',
    'Đi qua các ý tưởng nền tảng: lời gọi đệ quy rẽ nhánh và quy hoạch động tái sử dụng kết quả.',
    3
  ),
  (
    5,
    'Đồ thị',
    'graphs',
    'Quan sát BFS, DFS và tìm đường đi ngắn nhất lan dần qua từng đỉnh và từng cạnh của đồ thị.',
    4
  ),
  (
    6,
    'Cấu trúc cây',
    'trees',
    'Thêm, xoá, tìm kiếm trên cây nhị phân tìm kiếm và xem cây tự cân bằng lại sau mỗi thao tác.',
    5
  );

-- -----------------------------------------------------------------------------
-- 5.3. Thuật toán
-- -----------------------------------------------------------------------------
INSERT INTO algorithms (
  id,
  category_id,
  key,
  name,
  slug,
  description,
  time_complexity,
  space_complexity
)
OVERRIDING SYSTEM VALUE
VALUES
  (
    1,
    1,
    'bubble-sort',
    'Sắp xếp nổi bọt (Bubble Sort)',
    'bubble-sort',
    'So sánh từng cặp phần tử kề nhau và đổi chỗ nếu sai thứ tự; sau mỗi lượt, phần tử lớn nhất còn lại nổi về cuối. Dừng sớm khi một lượt không có lần đổi chỗ nào.',
    'O(n²)',
    'O(1)'
  ),
  (
    2,
    1,
    'selection-sort',
    'Sắp xếp chọn (Selection Sort)',
    'selection-sort',
    'Ở mỗi lượt, duyệt đoạn chưa sắp xếp để tìm giá trị nhỏ nhất rồi đổi nó về đầu đoạn; đoạn đã sắp xếp ở đầu mảng dài thêm một phần tử sau mỗi lượt.',
    'O(n²)',
    'O(1)'
  ),
  (
    3,
    1,
    'insertion-sort',
    'Sắp xếp chèn (Insertion Sort)',
    'insertion-sort',
    'Lấy lần lượt từng phần tử rồi đổi chỗ nó với phần tử kề bên trái chừng nào phần tử đó còn lớn hơn, nhờ vậy đoạn đầu mảng luôn đã sắp xếp; mảng gần đúng thứ tự chỉ tốn khoảng n lần so sánh.',
    'O(n²)',
    'O(1)'
  ),
  (
    4,
    1,
    'quick-sort',
    'Sắp xếp nhanh (Quick Sort)',
    'quick-sort',
    'Chọn phần tử cuối đoạn làm pivot, dồn các phần tử nhỏ hơn hoặc bằng pivot sang trái rồi đặt pivot vào giữa, sau đó sắp xếp đệ quy hai phần hai bên; trung bình O(n log n), xấu nhất O(n²).',
    'O(n log n)',
    'O(log n)'
  ),
  (
    5,
    1,
    'merge-sort',
    'Sắp xếp trộn (Merge Sort)',
    'merge-sort',
    'Chia đôi mảng, sắp xếp đệ quy từng nửa rồi trộn hai nửa đã sắp xếp bằng cách liên tục lấy phần tử nhỏ hơn ở đầu hai nửa; luôn O(n log n) nhưng cần thêm O(n) bộ nhớ phụ.',
    'O(n log n)',
    'O(n)'
  ),
  (
    6,
    2,
    'linear-search',
    'Tìm kiếm tuyến tính (Linear Search)',
    'linear-search',
    'Duyệt lần lượt từng phần tử từ đầu mảng và so sánh với giá trị cần tìm; dừng ngay khi gặp phần tử bằng nó, hoặc báo không tìm thấy khi đã xét hết mảng. Không cần mảng có thứ tự.',
    'O(n)',
    'O(1)'
  ),
  (
    7,
    2,
    'binary-search',
    'Tìm kiếm nhị phân (Binary Search)',
    'binary-search',
    'Trên mảng đã sắp xếp, so sánh giá trị cần tìm với phần tử ở giữa vùng đang xét rồi bỏ nửa không thể chứa nó; mỗi bước vùng tìm kiếm còn một nửa, đến khi tìm thấy hoặc rỗng.',
    'O(log n)',
    'O(1)'
  );

-- -----------------------------------------------------------------------------
-- 5.4. Độ phức tạp thuật toán
-- -----------------------------------------------------------------------------
INSERT INTO algorithm_complexities (
  id,
  algorithm_id,
  best_time,
  average_time,
  worst_time,
  space,
  is_stable,
  requires_sorted
)
OVERRIDING SYSTEM VALUE
VALUES
  (1, 1, 'O(n)', 'O(n²)', 'O(n²)', 'O(1)', true, NULL),
  (2, 2, 'O(n²)', 'O(n²)', 'O(n²)', 'O(1)', false, NULL),
  (3, 3, 'O(n)', 'O(n²)', 'O(n²)', 'O(1)', true, NULL),
  (4, 4, 'O(n log n)', 'O(n log n)', 'O(n²)', 'O(log n)', false, NULL),
  (5, 5, 'O(n log n)', 'O(n log n)', 'O(n log n)', 'O(n)', true, NULL),
  (6, 6, 'O(1)', 'O(n)', 'O(n)', 'O(1)', NULL, false),
  (7, 7, 'O(1)', 'O(log n)', 'O(log n)', 'O(1)', NULL, true);

-- -----------------------------------------------------------------------------
-- 5.5. Mã nguồn & mã giả
-- -----------------------------------------------------------------------------
INSERT INTO algorithm_source_codes (id, algorithm_id, kind, language, lines)
OVERRIDING SYSTEM VALUE
VALUES
  (
    1,
    7,
    'source',
    'cpp',
    '[
      "int binary_search(const int a[], int n, int key) {",
      "    int low = 0;",
      "    int high = n - 1;",
      "    while (low <= high) {",
      "        int mid = low + (high - low) / 2;",
      "        if (a[mid] == key) {",
      "            return mid;",
      "        }",
      "        if (a[mid] < key) {",
      "            low = mid + 1;",
      "        } else {",
      "            high = mid - 1;",
      "        }",
      "    }",
      "    return -1;",
      "}"
    ]'::jsonb
  ),
  (
    2,
    7,
    'pseudocode',
    '',
    '[
      "low = 0, high = n - 1",
      "trong khi low <= high",
      "  mid = ⌊(low + high) / 2⌋",
      "  nếu a[mid] == key",
      "    tìm thấy tại mid, dừng",
      "  nếu a[mid] < key",
      "    low = mid + 1",
      "  ngược lại",
      "    high = mid - 1",
      "không tìm thấy",
      "kết thúc"
    ]'::jsonb
  ),
  (
    3,
    1,
    'source',
    'cpp',
    '[
      "void bubble_sort(int a[], int n) {",
      "    for (int end = n - 1; end >= 1; end--) {",
      "        bool swapped = false;",
      "        for (int i = 0; i < end; i++) {",
      "            if (a[i] > a[i + 1]) {",
      "                std::swap(a[i], a[i + 1]);",
      "                swapped = true;",
      "            }",
      "        }",
      "        if (!swapped) {",
      "            break;",
      "        }",
      "    }",
      "}"
    ]'::jsonb
  ),
  (
    4,
    1,
    'pseudocode',
    '',
    '[
      "lặp end từ n - 1 giảm về 1",
      "  lặp i từ 0 đến end - 1",
      "    nếu a[i] > a[i + 1]",
      "      hoán đổi a[i], a[i + 1]",
      "  nếu không có hoán đổi: phần còn lại đã đúng thứ tự, dừng",
      "  a[end] đã đúng vị trí",
      "kết thúc"
    ]'::jsonb
  ),
  (
    5,
    3,
    'source',
    'cpp',
    '[
      "void insertion_sort(int a[], int n) {",
      "    for (int i = 1; i < n; i++) {",
      "        for (int j = i; j > 0; j--) {",
      "            if (a[j - 1] <= a[j]) {",
      "                break;",
      "            }",
      "            std::swap(a[j - 1], a[j]);",
      "        }",
      "    }",
      "}"
    ]'::jsonb
  ),
  (
    6,
    3,
    'pseudocode',
    '',
    '[
      "lặp i từ 0 đến n - 1",
      "  lặp j từ i giảm về 1",
      "    nếu a[j - 1] <= a[j]: dừng lặp j",
      "    hoán đổi a[j - 1], a[j]",
      "  a[0..i] đã được sắp xếp",
      "kết thúc"
    ]'::jsonb
  ),
  (
    7,
    6,
    'source',
    'cpp',
    '[
      "int linear_search(const int a[], int n, int key) {",
      "    for (int i = 0; i < n; i++) {",
      "        if (a[i] == key) {",
      "            return i;",
      "        }",
      "    }",
      "    return -1;",
      "}"
    ]'::jsonb
  ),
  (
    8,
    6,
    'pseudocode',
    '',
    '[
      "lặp i từ 0 đến n - 1",
      "  nếu a[i] == key",
      "    tìm thấy tại i, dừng",
      "không tìm thấy",
      "kết thúc"
    ]'::jsonb
  ),
  (
    9,
    5,
    'source',
    'cpp',
    '[
      "const int MAX_N = 100;",
      "",
      "void merge(int a[], int lo, int mid, int hi) {",
      "    int left[MAX_N];",
      "    int right[MAX_N];",
      "    int n1 = mid - lo + 1;",
      "    int n2 = hi - mid;",
      "    for (int i = 0; i < n1; i++) {",
      "        left[i] = a[lo + i];",
      "    }",
      "    for (int j = 0; j < n2; j++) {",
      "        right[j] = a[mid + 1 + j];",
      "    }",
      "    int i = 0;",
      "    int j = 0;",
      "    for (int k = lo; k <= hi; k++) {",
      "        if (j == n2 || (i < n1 && left[i] <= right[j])) {",
      "            a[k] = left[i++];",
      "        } else {",
      "            a[k] = right[j++];",
      "        }",
      "    }",
      "}",
      "",
      "void merge_sort(int a[], int lo, int hi) {",
      "    if (lo >= hi) {",
      "        return;",
      "    }",
      "    int mid = lo + (hi - lo) / 2;",
      "    merge_sort(a, lo, mid);",
      "    merge_sort(a, mid + 1, hi);",
      "    merge(a, lo, mid, hi);",
      "}"
    ]'::jsonb
  ),
  (
    10,
    5,
    'pseudocode',
    '',
    '[
      "hàm merge_sort(lo, hi)",
      "  nếu lo >= hi: trả về",
      "  mid = ⌊(lo + hi) / 2⌋",
      "  merge_sort(lo, mid)",
      "  merge_sort(mid + 1, hi)",
      "  left = a[lo..mid], right = a[mid + 1..hi], i = 0, j = 0",
      "  lặp k từ lo đến hi",
      "    nếu hết right hoặc (còn left và left[i] <= right[j])",
      "      a[k] = left[i], i = i + 1",
      "    ngược lại",
      "      a[k] = right[j], j = j + 1",
      "merge_sort(0, n - 1)",
      "a[0..n - 1] đã được sắp xếp",
      "kết thúc"
    ]'::jsonb
  ),
  (
    11,
    4,
    'source',
    'cpp',
    '[
      "void quick_sort(int arr[], int left, int right) {",
      "    if (left >= right) return;",
      "",
      "    int i = left;",
      "    int j = right;",
      "    int pivot = arr[left + (right - left) / 2];",
      "",
      "    do {",
      "        while (arr[i] < pivot) ++i;",
      "        while (arr[j] > pivot) --j;",
      "",
      "        if (i <= j) {",
      "            std::swap(arr[i], arr[j]);",
      "            ++i;",
      "            --j;",
      "        }",
      "    } while (i <= j);",
      "",
      "    if (left < j) {",
      "        quick_sort(arr, left, j);",
      "    }",
      "",
      "    if (i < right) {",
      "        quick_sort(arr, i, right);",
      "    }",
      "}"
    ]'::jsonb
  ),
  (
    12,
    4,
    'pseudocode',
    '',
    '[
      "hàm quick_sort(left, right)",
      "  nếu left > right: trả về",
      "  nếu left == right:",
      "    a[left] đã đúng vị trí",
      "    trả về",
      "  i = left",
      "  j = right",
      "  pivot = a[left + (right - left) / 2]",
      "  lặp",
      "    trong khi i <= right và a[i] < pivot",
      "      i tăng 1",
      "    trong khi j >= left và a[j] > pivot",
      "      j giảm 1",
      "    nếu i <= j",
      "      nếu a[i] != a[j]: hoán đổi a[i], a[j]",
      "      i = i + 1",
      "      j = j - 1",
      "  trong khi i <= j",
      "  nếu left < j: quick_sort(left, j)",
      "  nếu i < right: quick_sort(i, right)",
      "quick_sort(0, n - 1)",
      "kết thúc"
    ]'::jsonb
  ),
  (
    13,
    2,
    'source',
    'cpp',
    '[
      "void selection_sort(int a[], int n) {",
      "    for (int i = 0; i < n - 1; i++) {",
      "        int min = i;",
      "        for (int j = i + 1; j < n; j++) {",
      "            if (a[j] < a[min]) {",
      "                min = j;",
      "            }",
      "        }",
      "        if (min != i) {",
      "            std::swap(a[i], a[min]);",
      "        }",
      "    }",
      "}"
    ]'::jsonb
  ),
  (
    14,
    2,
    'pseudocode',
    '',
    '[
      "lặp i từ 0 đến n - 2",
      "  min = i",
      "  lặp j từ i + 1 đến n - 1",
      "    nếu a[j] < a[min]: min = j",
      "  nếu min != i: hoán đổi a[i], a[min]",
      "  a[i] đã đúng vị trí",
      "kết thúc"
    ]'::jsonb
  );

-- -----------------------------------------------------------------------------
-- 5.6. Lượt chạy mẫu
-- -----------------------------------------------------------------------------
INSERT INTO runs (id, algorithm_id, input, input_size, step_count, duration_ms)
OVERRIDING SYSTEM VALUE
VALUES
  (1, 1, '[5, 3, 8, 1, 9, 2]'::jsonb, 6, 45, 12),
  (2, 4, '[10, 7, 8, 9, 1, 5]'::jsonb, 6, 31, 8),
  (3, 7, '[1, 3, 5, 7, 9, 11]'::jsonb, 6, 4, 2);

-- -----------------------------------------------------------------------------
-- 5.7. Lớp học mẫu
-- -----------------------------------------------------------------------------
INSERT INTO classes (id, name, code, min_size, max_size, owner_id, status)
OVERRIDING SYSTEM VALUE
VALUES (
  1,
  'Lập trình thuật toán - K68A',
  'K68A2026',
  0,
  40,
  '00000000-0000-0000-0000-000000000002',
  'active'
);

INSERT INTO class_members (id, class_id, user_id, join_method, student_code)
OVERRIDING SYSTEM VALUE
VALUES
  (1, 1, '00000000-0000-0000-0000-000000000003', 'excel_import', '20210001'),
  (2, 1, '00000000-0000-0000-0000-000000000004', 'excel_import', '20210002'),
  (3, 1, '00000000-0000-0000-0000-000000000005', 'code', '20210003');

INSERT INTO class_import_jobs (
  id,
  class_id,
  uploaded_by,
  file_name,
  status,
  total_rows,
  success_rows,
  failed_rows,
  error_details,
  finished_at
)
OVERRIDING SYSTEM VALUE
VALUES (
  1,
  1,
  '00000000-0000-0000-0000-000000000002',
  'import-roster-3.csv',
  'done',
  3,
  3,
  0,
  '[]'::jsonb,
  now()
);

-- -----------------------------------------------------------------------------
-- 5.8. Câu hỏi mẫu (trắc nghiệm, điền khuyết, kết quả cuối cùng)
-- -----------------------------------------------------------------------------
INSERT INTO questions (id, created_by, type, content, allow_multiple)
OVERRIDING SYSTEM VALUE
VALUES
  (
    1,
    '00000000-0000-0000-0000-000000000002',
    'multiple_choice',
    'Sau vòng lặp đầu tiên của Bubble Sort (sắp xếp tăng dần), phần tử nào được đưa về đúng vị trí?',
    false
  ),
  (
    2,
    '00000000-0000-0000-0000-000000000002',
    'fill_blank',
    'Bubble Sort đổi chỗ hai phần tử liền kề khi phần tử đứng trước {{1}} phần tử đứng sau (sắp xếp tăng dần).',
    false
  ),
  (
    3,
    '00000000-0000-0000-0000-000000000002',
    'final_answer',
    'Độ phức tạp thời gian trung bình của Bubble Sort là gì?',
    false
  );

INSERT INTO question_options (id, question_id, content, is_correct, position)
OVERRIDING SYSTEM VALUE
VALUES
  (1, 1, 'Phần tử nhỏ nhất', false, 0),
  (2, 1, 'Phần tử lớn nhất', true, 1),
  (3, 1, 'Phần tử ở giữa', false, 2),
  (4, 1, 'Phần tử cuối cùng', false, 3);

INSERT INTO question_answer_keys (
  id,
  question_id,
  blank_index,
  accepted_value,
  match_mode
)
OVERRIDING SYSTEM VALUE
VALUES
  (1, 2, 1, 'lớn hơn', 'case_insensitive'),
  (2, 3, 1, 'O(n^2)', 'case_insensitive'),
  (3, 3, 1, 'O(n²)', 'case_insensitive'),
  (4, 3, 1, 'O(n2)', 'case_insensitive');

-- -----------------------------------------------------------------------------
-- 5.9. Đề thi & bài nộp mẫu
-- -----------------------------------------------------------------------------
INSERT INTO exams (
  id,
  class_id,
  created_by,
  title,
  description,
  status,
  deadline,
  published_at
)
OVERRIDING SYSTEM VALUE
VALUES (
  1,
  1,
  '00000000-0000-0000-0000-000000000002',
  'Kiểm tra 15 phút - Sắp xếp cơ bản',
  'Bài kiểm tra ngắn về Bubble Sort dành cho lớp K68A.',
  'published',
  now() + interval '7 days',
  now()
);

INSERT INTO exam_questions (id, exam_id, question_id, points, position)
OVERRIDING SYSTEM VALUE
VALUES
  (1, 1, 1, 1.00, 0),
  (2, 1, 2, 1.00, 1),
  (3, 1, 3, 1.00, 2);

INSERT INTO submissions (
  id,
  exam_id,
  student_id,
  status,
  started_at,
  submitted_at,
  score
)
OVERRIDING SYSTEM VALUE
VALUES
  (
    1,
    1,
    '00000000-0000-0000-0000-000000000003',
    'submitted',
    now() - interval '1 day',
    now() - interval '23 hours',
    2.00
  ),
  (
    2,
    1,
    '00000000-0000-0000-0000-000000000004',
    'in_progress',
    now() - interval '10 minutes',
    NULL,
    NULL
  );

INSERT INTO submission_answers (
  id,
  submission_id,
  exam_question_id,
  text_value,
  blank_values,
  is_correct,
  score
)
OVERRIDING SYSTEM VALUE
VALUES
  (1, 1, 1, NULL, NULL, true, 1.00),
  (2, 1, 2, NULL, '{"1": "lớn hơn"}'::jsonb, true, 1.00),
  (3, 1, 3, 'O(n)', NULL, false, 0.00);

INSERT INTO submission_answer_options (submission_answer_id, option_id)
VALUES
  (1, 2);

-- -----------------------------------------------------------------------------
-- 5.10. Đồng bộ sequence sau khi chèn id thủ công
-- -----------------------------------------------------------------------------
SELECT setval(pg_get_serial_sequence('categories', 'id'), (SELECT max(id) FROM categories));
SELECT setval(pg_get_serial_sequence('algorithms', 'id'), (SELECT max(id) FROM algorithms));
SELECT setval(pg_get_serial_sequence('runs', 'id'), (SELECT max(id) FROM runs));
SELECT setval(
  pg_get_serial_sequence('algorithm_complexities', 'id'),
  (SELECT max(id) FROM algorithm_complexities)
);
SELECT setval(
  pg_get_serial_sequence('algorithm_source_codes', 'id'),
  (SELECT max(id) FROM algorithm_source_codes)
);
SELECT setval(pg_get_serial_sequence('classes', 'id'), (SELECT max(id) FROM classes));
SELECT setval(pg_get_serial_sequence('class_members', 'id'), (SELECT max(id) FROM class_members));
SELECT setval(
  pg_get_serial_sequence('class_import_jobs', 'id'),
  (SELECT max(id) FROM class_import_jobs)
);
SELECT setval(pg_get_serial_sequence('questions', 'id'), (SELECT max(id) FROM questions));
SELECT setval(
  pg_get_serial_sequence('question_options', 'id'),
  (SELECT max(id) FROM question_options)
);
SELECT setval(
  pg_get_serial_sequence('question_answer_keys', 'id'),
  (SELECT max(id) FROM question_answer_keys)
);
SELECT setval(pg_get_serial_sequence('exams', 'id'), (SELECT max(id) FROM exams));
SELECT setval(
  pg_get_serial_sequence('exam_questions', 'id'),
  (SELECT max(id) FROM exam_questions)
);
SELECT setval(pg_get_serial_sequence('submissions', 'id'), (SELECT max(id) FROM submissions));
SELECT setval(
  pg_get_serial_sequence('submission_answers', 'id'),
  (SELECT max(id) FROM submission_answers)
);

COMMIT;
