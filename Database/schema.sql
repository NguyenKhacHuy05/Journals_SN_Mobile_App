--
-- PostgreSQL database dump
--

\restrict QTgaYf7MDbzFaI4CpVzwuTRfSzMJIwv2yAZZRqwI2x59g37kONnHVuwTVCrKA3I

-- Dumped from database version 18.6
-- Dumped by pg_dump version 18.6

-- Started on 2026-12-19 14:28:42

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- TOC entry 234 (class 1259 OID 24740)
-- Name: journal_comments; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.journal_comments (
    id integer NOT NULL,
    journal_id integer NOT NULL,
    user_id integer NOT NULL,
    content text NOT NULL,
    created_at timestamp without time zone,
    comment_type character varying(20) DEFAULT 'text'::character varying NOT NULL,
    image_url text,
    audio_url text,
    audio_duration integer DEFAULT 0,
    reply_to_id integer,
    reaction character varying(20),
    is_edited boolean DEFAULT false NOT NULL,
    edited_at timestamp without time zone
);


ALTER TABLE public.journal_comments OWNER TO postgres;

--
-- TOC entry 233 (class 1259 OID 24739)
-- Name: journal_comments_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.journal_comments_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.journal_comments_id_seq OWNER TO postgres;

--
-- TOC entry 5157 (class 0 OID 0)
-- Dependencies: 233
-- Name: journal_comments_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.journal_comments_id_seq OWNED BY public.journal_comments.id;


--
-- TOC entry 232 (class 1259 OID 24718)
-- Name: journal_reactions; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.journal_reactions (
    id integer NOT NULL,
    journal_id integer NOT NULL,
    user_id integer NOT NULL,
    created_at timestamp without time zone
);


ALTER TABLE public.journal_reactions OWNER TO postgres;

--
-- TOC entry 231 (class 1259 OID 24717)
-- Name: journal_reactions_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.journal_reactions_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.journal_reactions_id_seq OWNER TO postgres;

--
-- TOC entry 5158 (class 0 OID 0)
-- Dependencies: 231
-- Name: journal_reactions_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.journal_reactions_id_seq OWNED BY public.journal_reactions.id;


--
-- TOC entry 230 (class 1259 OID 24693)
-- Name: journals; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.journals (
    id integer NOT NULL,
    user_id integer NOT NULL,
    entry_date character varying(20) NOT NULL,
    title character varying(255) NOT NULL,
    content text,
    mood character varying(50),
    images text,
    todos text,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    audios text DEFAULT '[]'::text,
    visibility character varying(20) DEFAULT 'private'::character varying NOT NULL
);


ALTER TABLE public.journals OWNER TO postgres;

--
-- TOC entry 229 (class 1259 OID 24692)
-- Name: journals_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.journals_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.journals_id_seq OWNER TO postgres;

--
-- TOC entry 5159 (class 0 OID 0)
-- Dependencies: 229
-- Name: journals_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.journals_id_seq OWNED BY public.journals.id;


--
-- TOC entry 240 (class 1259 OID 24815)
-- Name: messages; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.messages (
    id integer NOT NULL,
    sender_id integer NOT NULL,
    receiver_id integer NOT NULL,
    content text NOT NULL,
    is_read boolean,
    created_at timestamp without time zone,
    msg_type character varying(20) DEFAULT 'text'::character varying NOT NULL,
    image_url text,
    audio_url text,
    audio_duration integer DEFAULT 0,
    read_at timestamp without time zone,
    reply_to_id integer,
    reaction character varying(20),
    is_recalled boolean DEFAULT false NOT NULL,
    is_edited boolean DEFAULT false NOT NULL,
    edited_at timestamp without time zone
);


ALTER TABLE public.messages OWNER TO postgres;

--
-- TOC entry 239 (class 1259 OID 24814)
-- Name: messages_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.messages_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.messages_id_seq OWNER TO postgres;

--
-- TOC entry 5160 (class 0 OID 0)
-- Dependencies: 239
-- Name: messages_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.messages_id_seq OWNED BY public.messages.id;


--
-- TOC entry 228 (class 1259 OID 16585)
-- Name: notes; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.notes (
    id integer NOT NULL,
    title character varying(255) NOT NULL,
    content text NOT NULL,
    created_at timestamp without time zone,
    updated_at timestamp without time zone,
    user_id integer NOT NULL
);


ALTER TABLE public.notes OWNER TO postgres;

--
-- TOC entry 227 (class 1259 OID 16584)
-- Name: notes_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.notes_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.notes_id_seq OWNER TO postgres;

--
-- TOC entry 5161 (class 0 OID 0)
-- Dependencies: 227
-- Name: notes_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.notes_id_seq OWNED BY public.notes.id;


--
-- TOC entry 238 (class 1259 OID 24785)
-- Name: notifications; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.notifications (
    id integer NOT NULL,
    user_id integer NOT NULL,
    actor_id integer NOT NULL,
    notif_type character varying(30) NOT NULL,
    journal_id integer,
    message character varying(255) NOT NULL,
    is_read boolean NOT NULL,
    created_at timestamp without time zone NOT NULL
);


ALTER TABLE public.notifications OWNER TO postgres;

--
-- TOC entry 237 (class 1259 OID 24784)
-- Name: notifications_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.notifications_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.notifications_id_seq OWNER TO postgres;

--
-- TOC entry 5162 (class 0 OID 0)
-- Dependencies: 237
-- Name: notifications_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.notifications_id_seq OWNED BY public.notifications.id;


--
-- TOC entry 220 (class 1259 OID 16456)
-- Name: products; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.products (
    id integer NOT NULL,
    name character varying(255) NOT NULL,
    image_url character varying(500),
    stock integer,
    price double precision NOT NULL,
    category_id integer NOT NULL,
    is_active boolean,
    sales_count integer
);


ALTER TABLE public.products OWNER TO postgres;

--
-- TOC entry 219 (class 1259 OID 16455)
-- Name: products_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.products_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.products_id_seq OWNER TO postgres;

--
-- TOC entry 5163 (class 0 OID 0)
-- Dependencies: 219
-- Name: products_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.products_id_seq OWNED BY public.products.id;


--
-- TOC entry 222 (class 1259 OID 16475)
-- Name: reviews; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.reviews (
    id integer NOT NULL,
    product_id integer NOT NULL,
    rating integer NOT NULL,
    comment text NOT NULL,
    created_at timestamp without time zone
);


ALTER TABLE public.reviews OWNER TO postgres;

--
-- TOC entry 221 (class 1259 OID 16474)
-- Name: reviews_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.reviews_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.reviews_id_seq OWNER TO postgres;

--
-- TOC entry 5164 (class 0 OID 0)
-- Dependencies: 221
-- Name: reviews_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.reviews_id_seq OWNED BY public.reviews.id;


--
-- TOC entry 224 (class 1259 OID 16551)
-- Name: roles; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.roles (
    id integer NOT NULL,
    name character varying(50) NOT NULL,
    description character varying(255)
);


ALTER TABLE public.roles OWNER TO postgres;

--
-- TOC entry 223 (class 1259 OID 16550)
-- Name: roles_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.roles_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.roles_id_seq OWNER TO postgres;

--
-- TOC entry 5165 (class 0 OID 0)
-- Dependencies: 223
-- Name: roles_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.roles_id_seq OWNED BY public.roles.id;


--
-- TOC entry 236 (class 1259 OID 24763)
-- Name: user_follows; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.user_follows (
    id integer NOT NULL,
    follower_id integer NOT NULL,
    following_id integer NOT NULL,
    created_at timestamp without time zone
);


ALTER TABLE public.user_follows OWNER TO postgres;

--
-- TOC entry 235 (class 1259 OID 24762)
-- Name: user_follows_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.user_follows_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.user_follows_id_seq OWNER TO postgres;

--
-- TOC entry 5166 (class 0 OID 0)
-- Dependencies: 235
-- Name: user_follows_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.user_follows_id_seq OWNED BY public.user_follows.id;


--
-- TOC entry 226 (class 1259 OID 16562)
-- Name: users; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.users (
    id integer NOT NULL,
    username character varying(50) NOT NULL,
    email character varying(100) NOT NULL,
    password_hash character varying(255) NOT NULL,
    role_id integer NOT NULL,
    is_active boolean DEFAULT true,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    reset_otp character varying(6),
    reset_otp_expiry timestamp without time zone,
    avatar text
);


ALTER TABLE public.users OWNER TO postgres;

--
-- TOC entry 225 (class 1259 OID 16561)
-- Name: users_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.users_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.users_id_seq OWNER TO postgres;

--
-- TOC entry 5167 (class 0 OID 0)
-- Dependencies: 225
-- Name: users_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.users_id_seq OWNED BY public.users.id;


--
-- TOC entry 4919 (class 2604 OID 24743)
-- Name: journal_comments id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.journal_comments ALTER COLUMN id SET DEFAULT nextval('public.journal_comments_id_seq'::regclass);


--
-- TOC entry 4918 (class 2604 OID 24721)
-- Name: journal_reactions id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.journal_reactions ALTER COLUMN id SET DEFAULT nextval('public.journal_reactions_id_seq'::regclass);


--
-- TOC entry 4913 (class 2604 OID 24696)
-- Name: journals id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.journals ALTER COLUMN id SET DEFAULT nextval('public.journals_id_seq'::regclass);


--
-- TOC entry 4925 (class 2604 OID 24818)
-- Name: messages id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.messages ALTER COLUMN id SET DEFAULT nextval('public.messages_id_seq'::regclass);


--
-- TOC entry 4912 (class 2604 OID 16588)
-- Name: notes id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.notes ALTER COLUMN id SET DEFAULT nextval('public.notes_id_seq'::regclass);


--
-- TOC entry 4924 (class 2604 OID 24788)
-- Name: notifications id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.notifications ALTER COLUMN id SET DEFAULT nextval('public.notifications_id_seq'::regclass);


--
-- TOC entry 4906 (class 2604 OID 16459)
-- Name: products id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.products ALTER COLUMN id SET DEFAULT nextval('public.products_id_seq'::regclass);


--
-- TOC entry 4907 (class 2604 OID 16478)
-- Name: reviews id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.reviews ALTER COLUMN id SET DEFAULT nextval('public.reviews_id_seq'::regclass);


--
-- TOC entry 4908 (class 2604 OID 16554)
-- Name: roles id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.roles ALTER COLUMN id SET DEFAULT nextval('public.roles_id_seq'::regclass);


--
-- TOC entry 4923 (class 2604 OID 24766)
-- Name: user_follows id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.user_follows ALTER COLUMN id SET DEFAULT nextval('public.user_follows_id_seq'::regclass);


--
-- TOC entry 4909 (class 2604 OID 16565)
-- Name: users id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.users ALTER COLUMN id SET DEFAULT nextval('public.users_id_seq'::regclass);


--
-- TOC entry 5145 (class 0 OID 24740)
-- Dependencies: 234
-- Data for Name: journal_comments; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.journal_comments (id, journal_id, user_id, content, created_at, comment_type, image_url, audio_url, audio_duration, reply_to_id, reaction, is_edited, edited_at) FROM stdin;
1	8	3	đã nhìn thấy	2026-11-29 10:20:48.259068	text	\N	\N	0	\N	\N	f	\N
2	8	1	...	2026-12-03 15:08:31.552903	text	\N	\N	0	\N	\N	f	\N
3	9	1	a a a	2026-12-05 02:31:19.476834	text	\N	\N	0	\N	\N	f	\N
4	8	4	.........	2026-12-05 02:44:55.813958	text	\N	\N	0	\N	\N	f	\N
5	10	1	1 2 3	2026-12-05 02:57:02.917018	text	\N	\N	0	\N	\N	f	\N
6	11	3	đã nhìn thấy	2026-12-08 13:34:10.280325	text	\N	\N	0	\N	\N	f	\N
7	13	1	💯	2026-12-16 02:53:30.198442	sticker	\N	\N	0	\N	\N	f	\N
8	13	1		2026-12-16 02:54:04.796965	gif	https://media.giphy.com/media/JIX9t2j0ZTN9S/giphy.gif	\N	0	7	😢	f	\N
\.


--
-- TOC entry 5143 (class 0 OID 24718)
-- Dependencies: 232
-- Data for Name: journal_reactions; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.journal_reactions (id, journal_id, user_id, created_at) FROM stdin;
2	8	3	2026-11-29 10:20:39.709669
4	9	3	2026-12-03 12:51:35.043483
6	8	1	2026-12-05 02:31:08.286669
7	10	3	2026-12-05 02:44:00.986788
8	10	4	2026-12-05 02:44:42.007584
10	8	4	2026-12-05 02:44:48.864309
13	10	1	2026-12-05 02:56:47.93966
14	9	1	2026-12-05 02:58:18.358851
15	9	4	2026-12-05 02:58:20.089696
16	11	3	2026-12-08 13:33:41.954464
17	12	2	2026-12-08 13:54:35.278341
18	10	2	2026-12-08 13:54:38.23075
19	8	2	2026-12-08 13:54:40.35503
20	9	2	2026-12-08 13:54:41.744532
21	11	1	2026-12-08 13:56:09.192225
22	13	1	2026-12-16 01:50:11.550024
23	13	4	2026-12-16 02:20:40.221813
24	12	4	2026-12-16 02:20:43.521239
\.


--
-- TOC entry 5141 (class 0 OID 24693)
-- Dependencies: 230
-- Data for Name: journals; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.journals (id, user_id, entry_date, title, content, mood, images, todos, created_at, updated_at, audios, visibility) FROM stdin;
1	1	2026-11-22	Nhật ký ngày đầu	Đã thực hiện bổ sung chứ năng viết nhật ký	Bình yên	["/uploads/journals/ebb2b643f25d46f4b4bc0391a52ebeec.png"]	[{"id": "1795340010170000_0", "text": "Kiểm tra và chỉnh sửa lỗi", "is_done": false, "source_note": "Hoàn thiện hệ thống"}, {"id": "1795340026922", "text": "Lưu thành quả", "is_done": false, "source_note": null}]	2026-11-22 16:33:19.129206	2026-11-25 20:34:43.444513	[]	private
2	1	2026-11-26	NK ngày 2	Test data ảnh	Tích cực	["/uploads/journals/102990487d484c9dbe6fbd2f54952802.png"]	[{"id": "1795613891524", "is_done": true, "source_note": null, "text": "Kiểm tra hình ảnh đã lưu dưới dạng file png chưa"}]	2026-11-25 20:38:13.843035	2026-11-25 20:48:32.147156	[]	private
3	1	2026-11-27	NK ngày 3	Ghi âm nhật ký	Tích cực	[]	[]	2026-11-27 19:48:00.463097	2026-11-27 19:48:00.463097	["/uploads/audios/52d18274395d48f99b2f718c6c0491c5.mp3"]	private
4	1	2026-11-27	Nhật ký ngày 27/11/2026		Bận rộn	["/uploads/journals/5c921a064b4446f2929951892ef3d53e.png"]	[]	2026-11-27 20:35:54.459724	2026-11-27 20:35:54.459724	[]	private
5	1	2026-11-27	Nhật ký ngày 27/11/2026		Tích cực	[]	[]	2026-11-27 20:36:23.390815	2026-11-27 20:36:23.390815	["/uploads/audios/8792d61d2a8441678ed76839bc658a70.mp3"]	private
6	1	2026-11-27	Nhật ký ngày 27/11/2026		Tích cực	[]	[]	2026-11-27 20:36:47.221497	2026-11-27 20:36:47.221497	["/uploads/audios/03ea362bcc28429e93fe8bed7c1fd9c3.mp3"]	private
7	1	2026-11-27	Nhật ký ngày 27/11/2026		Tích cực	["/uploads/journals/6784afcbc6bc4da8b8fae4962fcc67a2.png"]	[]	2026-11-27 20:39:35.978717	2026-11-27 20:39:35.978717	[]	private
9	4	2026-12-02	Cảm nhận về chức năng nhật ký công khai	một chức năng mới thú vị rất đáng trải nghiệm, làm website trở thành một nền tảng mạng xã hội phong phú và đa dạng.	Bình yên	[]	[]	2026-12-02 18:08:41.75301	2026-12-02 18:08:41.75301	[]	public
8	1	2026-11-29	First Public Journal	Kiểm tra chức năng nhật ký công khai	Năng suất	["/uploads/journals/46e251a621534f42ad8116a6dd5ab925.png"]	[{"id": "1795947589335", "is_done": false, "source_note": null, "text": "Tìm thấy nhật ký công khai"}]	2026-11-29 17:19:53.967959	2026-12-03 19:47:46.547174	[]	public
10	3	2026-12-05	Chức năng thông báo	bổ sung chức năng thông báo đến các người dùng	Bình yên	["/uploads/journals/5c5e6844e9a347598c64115644a0ada6.png"]	[]	2026-12-05 09:43:42.435491	2026-12-05 09:43:42.435491	[]	public
11	1	2026-12-08	Chế độ hiển thị	bổ sung chế độ bạn bè và người theo dõi,....	Tích cực	[]	[]	2026-12-08 20:32:55.547179	2026-12-08 20:32:55.547179	[]	friends
12	2	2026-12-08	Bổ sung tìm kiếm hồ sơ	nâng cấp tìm kiếm không còn chỉ tìm kiếm nhật ký mà còn tìm kiếm hồ sơ người dùng	Tích cực	["/uploads/journals/9d2a50cb008b43ce9c5960ac13de8a25.png"]	[]	2026-12-08 20:54:10.549577	2026-12-16 08:47:13.350939	[]	public
13	2	2026-12-16	Chức năng nhắn tin	bổ sung chức năng nhắn tin là một trong những chức năng chính	Suy tư	["/uploads/journals/5b43a611fcf04a5ea6250a48ad554efe.png"]	[{"text": "Nhắn tin cơ bản", "is_done": false}, {"text": "Sửa, xoá", "is_done": false}]	2026-12-16 08:49:26.179823	2026-12-16 08:49:26.179823	[]	public
\.


--
-- TOC entry 5151 (class 0 OID 24815)
-- Dependencies: 240
-- Data for Name: messages; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.messages (id, sender_id, receiver_id, content, is_read, created_at, msg_type, image_url, audio_url, audio_duration, read_at, reply_to_id, reaction, is_recalled, is_edited, edited_at) FROM stdin;
1	3	1	1	t	2026-12-11 13:28:33.113387	text	\N	\N	0	\N	\N	\N	f	f	\N
2	1	3	22222	t	2026-12-11 13:29:17.46549	text	\N	\N	0	\N	\N	\N	f	f	\N
3	4	1	Hello	t	2026-12-16 01:17:52.198884	text	\N	\N	0	\N	\N	👍	f	f	\N
4	1	4	...	t	2026-12-16 01:43:32.232229	text	\N	\N	0	2026-12-16 02:20:08.471514	3	\N	f	f	\N
5	1	4	246	t	2026-12-16 01:43:55.466719	text	\N	\N	0	2026-12-16 02:20:08.471514	\N	\N	t	f	\N
6	1	4		t	2026-12-16 01:45:24.477836	image	/uploads/chat_images/acd68f44cc544df6875bb187c2ff37a8.jpg	\N	0	2026-12-16 02:20:08.471514	\N	\N	f	f	\N
7	1	4		t	2026-12-16 01:51:36.017525	audio	\N	/uploads/chat_audios/d927320080504dd4b7b1a8cc369f6348.m4a	6	2026-12-16 02:20:08.471514	\N	😮	f	f	\N
8	4	1	🥳	t	2026-12-16 02:20:13.157506	sticker	\N	\N	0	2026-12-16 02:25:22.77014	\N	\N	f	f	\N
9	4	1		t	2026-12-16 02:20:21.281208	gif	https://media.giphy.com/media/5VKbvrjxpVJCM/giphy.gif	\N	0	2026-12-16 02:25:22.77014	\N	😂	f	f	\N
\.


--
-- TOC entry 5139 (class 0 OID 16585)
-- Dependencies: 228
-- Data for Name: notes; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.notes (id, title, content, created_at, updated_at, user_id) FROM stdin;
1	Hoàn thiện backend	Hoàn thiện API	2026-10-29 14:00:32.170329	2026-10-29 14:00:32.170329	1
2	Hoàn thiện hệ thống	Kiểm tra và chỉnh sửa lỗi	2026-11-03 12:52:44.525263	2026-11-03 12:52:44.525263	1
3	Cập nhật giao diện flutter	Bổ sung giao diện cho các chưng năng API mới	2026-11-03 12:58:54.908061	2026-11-03 12:58:54.908061	1
5	Ghi chú IP	<p>Tạo kiểm thử ghi chú<span class="ql-cursor">﻿</span><img src="data:image/webp;base64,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"><br></p>	2026-11-06 13:08:36.747652	2026-11-06 13:40:10.424497	1
\.


--
-- TOC entry 5149 (class 0 OID 24785)
-- Dependencies: 238
-- Data for Name: notifications; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.notifications (id, user_id, actor_id, notif_type, journal_id, message, is_read, created_at) FROM stdin;
1	4	1	comment	9	admin đã bình luận về nhật ký "Cảm nhận về chức năng nhật ký công khai" của bạn.	f	2026-12-05 02:31:19.483917
3	1	3	new_post	10	khachuy vừa chia sẻ nhật ký mới: "Chức năng thông báo".	t	2026-12-05 02:43:43.156289
4	1	4	comment	8	TranVanA đã bình luận về nhật ký "First Public Journal" của bạn.	t	2026-12-05 02:44:55.817499
2	3	1	follow	\N	admin đã bắt đầu theo dõi hồ sơ của bạn.	t	2026-12-05 02:40:09.08289
8	4	1	like	9	admin đã thích nhật ký "Cảm nhận về chức năng nhật ký công khai" của bạn.	f	2026-12-05 02:58:18.359739
9	4	1	follow	\N	admin đã bắt đầu theo dõi hồ sơ của bạn.	f	2026-12-05 02:58:41.008209
11	1	3	like	11	khachuy đã thích nhật ký "Chế độ hiển thị" của bạn.	f	2026-12-08 13:33:41.957462
12	1	3	comment	11	khachuy đã bình luận về nhật ký "Chế độ hiển thị" của bạn.	f	2026-12-08 13:34:10.283337
10	3	1	new_post	11	admin vừa chia sẻ nhật ký mới: "Chế độ hiển thị".	t	2026-12-08 13:32:55.558567
6	3	1	like	10	admin đã thích nhật ký "Chức năng thông báo" của bạn.	t	2026-12-05 02:56:47.940659
5	3	1	like	10	admin đã thích nhật ký "Chức năng thông báo" của bạn.	t	2026-12-05 02:56:40.838292
7	3	1	comment	10	admin đã bình luận về nhật ký "Chức năng thông báo" của bạn.	t	2026-12-05 02:57:02.920004
13	1	4	follow	\N	TranVanA đã bắt đầu theo dõi hồ sơ của bạn.	f	2026-12-08 13:36:05.749428
14	3	2	like	10	john đã thích nhật ký "Chức năng thông báo" của bạn.	f	2026-12-08 13:54:38.235749
15	1	2	like	8	john đã thích nhật ký "First Public Journal" của bạn.	f	2026-12-08 13:54:40.359623
16	4	2	like	9	john đã thích nhật ký "Cảm nhận về chức năng nhật ký công khai" của bạn.	f	2026-12-08 13:54:41.747541
17	2	1	like	13	admin đã thích nhật ký "Chức năng nhắn tin" của bạn.	f	2026-12-16 01:50:11.560543
18	2	4	like	13	TranVanA đã thích nhật ký "Chức năng nhắn tin" của bạn.	f	2026-12-16 02:20:40.225928
19	2	4	like	12	TranVanA đã thích nhật ký "Bổ sung tìm kiếm hồ sơ" của bạn.	f	2026-12-16 02:20:43.522239
20	2	4	follow	\N	TranVanA đã bắt đầu theo dõi hồ sơ của bạn.	f	2026-12-16 02:20:47.872433
\.


--
-- TOC entry 5131 (class 0 OID 16456)
-- Dependencies: 220
-- Data for Name: products; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.products (id, name, image_url, stock, price, category_id, is_active, sales_count) FROM stdin;
1	Điện thoại 1	https://picsum.photos/200?random=1792500719389	4	7000000	1	\N	\N
2	Điện thoại 2	https://picsum.photos/200?random=1792500743982	9	8500000	1	t	\N
3	Điện thoại 3	https://picsum.photos/200?random=1792500776333	1	4800000	1	t	0
4	Tai nghe Bluetooth True Wireless	https://picsum.photos/400/400?random=1	50	590000	1	t	0
5	Bàn phím cơ Không dây RGB	https://picsum.photos/400/400?random=2	30	1250000	1	t	0
6	Sạc dự phòng 20000mAh Sạc nhanh 22.5W	https://picsum.photos/400/400?random=3	100	450000	1	t	0
7	Nồi chiên không dầu 5.5L	https://picsum.photos/400/400?random=4	25	1890000	2	t	0
8	Máy hút bụi cầm tay không dây	https://picsum.photos/400/400?random=5	40	950000	2	t	0
9	Ấm siêu tốc inox 304 1.8L	https://picsum.photos/400/400?random=6	80	280000	2	t	0
10	Áo sơ mi nam dài tay Oxford	https://picsum.photos/400/400?random=7	60	350000	3	t	0
11	Váy đầm nữ dáng xòe Vintage	https://picsum.photos/400/400?random=8	45	420000	3	t	0
12	Balo thời trang chống nước Laptop 15.6 inch	https://picsum.photos/400/400?random=9	70	290000	3	t	0
13	Kem dưỡng ẩm sáng da Vitamin C	https://picsum.photos/400/400?random=10	90	310000	4	t	0
14	Son thỏi lì lâu trôi cao cấp	https://picsum.photos/400/400?random=11	120	250000	4	t	0
15	Sữa rửa mặt dịu nhẹ cho da nhạy cảm	https://picsum.photos/400/400?random=12	85	180000	4	t	0
16	Sữa bột công thức cho bé 1-3 tuổi 800g	https://picsum.photos/400/400?random=13	50	680000	7	t	0
17	Tã dán cao cấp size M 50 miếng	https://picsum.photos/400/400?random=14	110	320000	7	t	0
18	Bộ đồ chơi lắp ráp phát triển trí tuệ	https://picsum.photos/400/400?random=15	35	230000	7	t	0
19	Bộ chăn ga gối cotton Tencel cao cấp	https://picsum.photos/400/400?random=16	20	1150000	8	t	0
20	Đèn bàn học LED chống cận thị	https://picsum.photos/400/400?random=17	65	290000	8	t	0
21	Thảm lau chân mầm đá siêu thấm hút	https://picsum.photos/400/400?random=18	150	85000	8	t	0
22	Thảm tập Yoga TPE chống trượt 6mm	https://picsum.photos/400/400?random=19	55	260000	9	t	0
23	Giày chạy bộ nam thể thao nhẹ êm	https://picsum.photos/400/400?random=20	40	780000	9	t	0
24	Bình nước thể thao 1L chống tràn	https://picsum.photos/400/400?random=21	100	120000	9	t	0
25	Cà phê hòa tan đậm đà 3in1 Hộp 20 gói	https://picsum.photos/400/400?random=22	200	65000	10	t	0
26	Hạt điều rang muối vỏ lụa Hũ 500g	https://picsum.photos/400/400?random=23	75	140000	10	t	0
27	Mật ong nguyên chất 100% Chai 500ml	https://picsum.photos/400/400?random=24	60	195000	10	t	0
28	Sách - Tâm Lý Học Về Tiền	https://picsum.photos/400/400?random=25	80	135000	11	t	0
29	Bộ 10 bút gel ngòi 0.5mm mực xanh	https://picsum.photos/400/400?random=26	300	45000	11	t	0
30	Sổ tay bìa da A5 cao cấp 200 trang	https://picsum.photos/400/400?random=27	90	75000	11	t	0
31	Bơm xe máy ô tô mini điện tử tự ngắt	https://picsum.photos/400/400?random=28	45	480000	12	t	0
32	Dung dịch rửa xe tạo bọt tuyết đậm đặc 1L	https://picsum.photos/400/400?random=29	110	110000	12	t	0
33	Giá đỡ điện thoại xe máy chống rung	https://picsum.photos/400/400?random=30	130	95000	12	t	0
\.


--
-- TOC entry 5133 (class 0 OID 16475)
-- Dependencies: 222
-- Data for Name: reviews; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.reviews (id, product_id, rating, comment, created_at) FROM stdin;
1	3	5	Sp tốt	2026-10-18 03:03:05.994616
2	1	3	sản phẩm chưa xứng đáng với giá tiền	2026-10-20 13:26:02.243323
3	1	5	ok	2026-10-20 13:51:22.080443
4	1	5	999	2026-10-20 13:53:11.624322
5	4	5	99999	2026-10-20 13:53:57.454136
6	11	5	kkkkkkkk	2026-10-20 13:54:24.337196
7	1	3	ggggg	2026-10-20 14:02:14.985347
8	2	5	112233	2026-10-20 14:02:39.047225
9	28	4	sách hayy	2026-10-21 10:25:01.68284
10	5	2	Quá đắt	2026-10-21 10:27:00.521119
\.


--
-- TOC entry 5135 (class 0 OID 16551)
-- Dependencies: 224
-- Data for Name: roles; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.roles (id, name, description) FROM stdin;
1	admin	Quản trị viên hệ thống
2	user	Người dùng thông thường
\.


--
-- TOC entry 5147 (class 0 OID 24763)
-- Dependencies: 236
-- Data for Name: user_follows; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.user_follows (id, follower_id, following_id, created_at) FROM stdin;
1	3	1	2026-11-29 10:21:02.622086
3	1	3	2026-12-05 02:40:09.079987
4	1	4	2026-12-05 02:58:41.005162
6	4	2	2026-12-16 02:20:47.862438
\.


--
-- TOC entry 5137 (class 0 OID 16562)
-- Dependencies: 226
-- Data for Name: users; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.users (id, username, email, password_hash, role_id, is_active, created_at, reset_otp, reset_otp_expiry, avatar) FROM stdin;
2	john	john@yopmail.com	scrypt:32768:8:1$frxJNnsbGxeE6v8R$54bc08eb69ce290688eb987b176313512e4ad336f5d3cdac5bd7de364a2ab78fe826987736abd358cff82a47e87d2e531bc994a6d5c3f5bc1a75ec8c89118ce2	2	t	2026-10-26 19:59:34.059636	\N	\N	\N
3	khachuy	nguyenkhuyhk123@gmail.com	scrypt:32768:8:1$m2a4M0NedteTrwuS$3899767cd01f8bfd181d04afd8032633f89074c0d828a042180837171eae4cd4f965939c00f9382b717259147666729770da83828bd8c78d3edf23f680101a05	1	t	2026-10-26 20:46:24.007742	052139	2026-11-13 13:20:16.606431	\N
4	TranVanA	A123@yopmail.com	scrypt:32768:8:1$030VAtUFzMriar6K$9cd3f8676cb2ba92c3bbfab9015a6bfad16db30e609c1bd3f88cf71fb46b244446048dedb9b0541d17ecfe92dc225e0cf143062adc163e32f80470179ad1e461	2	t	2026-10-29 20:29:51.241292	389163	2026-11-13 14:06:01.476347	\N
1	admin	admin@yopmail.com	scrypt:32768:8:1$5MmwDe2yHcmsLYUr$091f9240ed4b46550825155531fe16610cd2063595d94b410ea2589504e1b2b4d5467672567f78c6d93ec98bedbaf896704c6acc88961eb6a276416783ad4f42	1	t	2026-10-26 19:59:34.059636	\N	\N	/uploads/avatars/9ff039e3d69849d4a47b060b71ffc962.png
\.


--
-- TOC entry 5168 (class 0 OID 0)
-- Dependencies: 233
-- Name: journal_comments_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.journal_comments_id_seq', 8, true);


--
-- TOC entry 5169 (class 0 OID 0)
-- Dependencies: 231
-- Name: journal_reactions_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.journal_reactions_id_seq', 24, true);


--
-- TOC entry 5170 (class 0 OID 0)
-- Dependencies: 229
-- Name: journals_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.journals_id_seq', 13, true);


--
-- TOC entry 5171 (class 0 OID 0)
-- Dependencies: 239
-- Name: messages_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.messages_id_seq', 9, true);


--
-- TOC entry 5172 (class 0 OID 0)
-- Dependencies: 227
-- Name: notes_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.notes_id_seq', 5, true);


--
-- TOC entry 5173 (class 0 OID 0)
-- Dependencies: 237
-- Name: notifications_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.notifications_id_seq', 20, true);


--
-- TOC entry 5174 (class 0 OID 0)
-- Dependencies: 219
-- Name: products_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.products_id_seq', 33, true);


--
-- TOC entry 5175 (class 0 OID 0)
-- Dependencies: 221
-- Name: reviews_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.reviews_id_seq', 10, true);


--
-- TOC entry 5176 (class 0 OID 0)
-- Dependencies: 223
-- Name: roles_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.roles_id_seq', 2, true);


--
-- TOC entry 5177 (class 0 OID 0)
-- Dependencies: 235
-- Name: user_follows_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.user_follows_id_seq', 6, true);


--
-- TOC entry 5178 (class 0 OID 0)
-- Dependencies: 225
-- Name: users_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.users_id_seq', 4, true);


--
-- TOC entry 4956 (class 2606 OID 24751)
-- Name: journal_comments journal_comments_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.journal_comments
    ADD CONSTRAINT journal_comments_pkey PRIMARY KEY (id);


--
-- TOC entry 4952 (class 2606 OID 24726)
-- Name: journal_reactions journal_reactions_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.journal_reactions
    ADD CONSTRAINT journal_reactions_pkey PRIMARY KEY (id);


--
-- TOC entry 4950 (class 2606 OID 24706)
-- Name: journals journals_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.journals
    ADD CONSTRAINT journals_pkey PRIMARY KEY (id);


--
-- TOC entry 4965 (class 2606 OID 24826)
-- Name: messages messages_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.messages
    ADD CONSTRAINT messages_pkey PRIMARY KEY (id);


--
-- TOC entry 4948 (class 2606 OID 16596)
-- Name: notes notes_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.notes
    ADD CONSTRAINT notes_pkey PRIMARY KEY (id);


--
-- TOC entry 4963 (class 2606 OID 24797)
-- Name: notifications notifications_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.notifications
    ADD CONSTRAINT notifications_pkey PRIMARY KEY (id);


--
-- TOC entry 4933 (class 2606 OID 16466)
-- Name: products products_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.products
    ADD CONSTRAINT products_pkey PRIMARY KEY (id);


--
-- TOC entry 4936 (class 2606 OID 16486)
-- Name: reviews reviews_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT reviews_pkey PRIMARY KEY (id);


--
-- TOC entry 4938 (class 2606 OID 16560)
-- Name: roles roles_name_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.roles
    ADD CONSTRAINT roles_name_key UNIQUE (name);


--
-- TOC entry 4940 (class 2606 OID 16558)
-- Name: roles roles_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.roles
    ADD CONSTRAINT roles_pkey PRIMARY KEY (id);


--
-- TOC entry 4958 (class 2606 OID 24773)
-- Name: user_follows uq_follower_following; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.user_follows
    ADD CONSTRAINT uq_follower_following UNIQUE (follower_id, following_id);


--
-- TOC entry 4954 (class 2606 OID 24728)
-- Name: journal_reactions uq_journal_user_reaction; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.journal_reactions
    ADD CONSTRAINT uq_journal_user_reaction UNIQUE (journal_id, user_id);


--
-- TOC entry 4960 (class 2606 OID 24771)
-- Name: user_follows user_follows_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.user_follows
    ADD CONSTRAINT user_follows_pkey PRIMARY KEY (id);


--
-- TOC entry 4942 (class 2606 OID 16578)
-- Name: users users_email_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_email_key UNIQUE (email);


--
-- TOC entry 4944 (class 2606 OID 16574)
-- Name: users users_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_pkey PRIMARY KEY (id);


--
-- TOC entry 4946 (class 2606 OID 16576)
-- Name: users users_username_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_username_key UNIQUE (username);


--
-- TOC entry 4961 (class 1259 OID 24813)
-- Name: ix_notifications_user_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX ix_notifications_user_id ON public.notifications USING btree (user_id);


--
-- TOC entry 4930 (class 1259 OID 16472)
-- Name: ix_products_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX ix_products_id ON public.products USING btree (id);


--
-- TOC entry 4931 (class 1259 OID 16473)
-- Name: ix_products_name; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX ix_products_name ON public.products USING btree (name);


--
-- TOC entry 4934 (class 1259 OID 16492)
-- Name: ix_reviews_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX ix_reviews_id ON public.reviews USING btree (id);


--
-- TOC entry 4967 (class 2606 OID 16579)
-- Name: users fk_users_roles; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT fk_users_roles FOREIGN KEY (role_id) REFERENCES public.roles(id) ON DELETE RESTRICT;


--
-- TOC entry 4972 (class 2606 OID 24752)
-- Name: journal_comments journal_comments_journal_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.journal_comments
    ADD CONSTRAINT journal_comments_journal_id_fkey FOREIGN KEY (journal_id) REFERENCES public.journals(id) ON DELETE CASCADE;


--
-- TOC entry 4973 (class 2606 OID 24852)
-- Name: journal_comments journal_comments_reply_to_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.journal_comments
    ADD CONSTRAINT journal_comments_reply_to_id_fkey FOREIGN KEY (reply_to_id) REFERENCES public.journal_comments(id) ON DELETE SET NULL;


--
-- TOC entry 4974 (class 2606 OID 24757)
-- Name: journal_comments journal_comments_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.journal_comments
    ADD CONSTRAINT journal_comments_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- TOC entry 4970 (class 2606 OID 24729)
-- Name: journal_reactions journal_reactions_journal_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.journal_reactions
    ADD CONSTRAINT journal_reactions_journal_id_fkey FOREIGN KEY (journal_id) REFERENCES public.journals(id) ON DELETE CASCADE;


--
-- TOC entry 4971 (class 2606 OID 24734)
-- Name: journal_reactions journal_reactions_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.journal_reactions
    ADD CONSTRAINT journal_reactions_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- TOC entry 4969 (class 2606 OID 24707)
-- Name: journals journals_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.journals
    ADD CONSTRAINT journals_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- TOC entry 4980 (class 2606 OID 24832)
-- Name: messages messages_receiver_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.messages
    ADD CONSTRAINT messages_receiver_id_fkey FOREIGN KEY (receiver_id) REFERENCES public.users(id);


--
-- TOC entry 4981 (class 2606 OID 24840)
-- Name: messages messages_reply_to_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.messages
    ADD CONSTRAINT messages_reply_to_id_fkey FOREIGN KEY (reply_to_id) REFERENCES public.messages(id);


--
-- TOC entry 4982 (class 2606 OID 24827)
-- Name: messages messages_sender_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.messages
    ADD CONSTRAINT messages_sender_id_fkey FOREIGN KEY (sender_id) REFERENCES public.users(id);


--
-- TOC entry 4968 (class 2606 OID 16597)
-- Name: notes notes_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.notes
    ADD CONSTRAINT notes_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- TOC entry 4977 (class 2606 OID 24803)
-- Name: notifications notifications_actor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.notifications
    ADD CONSTRAINT notifications_actor_id_fkey FOREIGN KEY (actor_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- TOC entry 4978 (class 2606 OID 24808)
-- Name: notifications notifications_journal_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.notifications
    ADD CONSTRAINT notifications_journal_id_fkey FOREIGN KEY (journal_id) REFERENCES public.journals(id) ON DELETE CASCADE;


--
-- TOC entry 4979 (class 2606 OID 24798)
-- Name: notifications notifications_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.notifications
    ADD CONSTRAINT notifications_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- TOC entry 4966 (class 2606 OID 16487)
-- Name: reviews reviews_product_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT reviews_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.products(id) ON DELETE CASCADE;


--
-- TOC entry 4975 (class 2606 OID 24774)
-- Name: user_follows user_follows_follower_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.user_follows
    ADD CONSTRAINT user_follows_follower_id_fkey FOREIGN KEY (follower_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- TOC entry 4976 (class 2606 OID 24779)
-- Name: user_follows user_follows_following_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.user_follows
    ADD CONSTRAINT user_follows_following_id_fkey FOREIGN KEY (following_id) REFERENCES public.users(id) ON DELETE CASCADE;


-- Completed on 2026-12-19 14:28:43

--
-- PostgreSQL database dump complete
--

\unrestrict QTgaYf7MDbzFaI4CpVzwuTRfSzMJIwv2yAZZRqwI2x59g37kONnHVuwTVCrKA3I

