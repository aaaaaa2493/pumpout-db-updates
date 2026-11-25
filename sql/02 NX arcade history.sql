-- Iteration 02: backfill NX Arcade and Special Zone after 00 and 01.
-- Pump Haven song lists and mix appearances:
-- https://web.archive.org/web/20200123070009/http://www.ph-online.net/html/ph_songlist1.html
-- https://web.archive.org/web/20200128132832/http://www.ph-online.net/html/ph_songlist2.html
-- https://web.archive.org/web/20200122221553/http://www.ph-online.net/html/ph_songlist3.html
-- https://web.archive.org/web/20200220213317/http://www.ph-online.net/html/ph_songlist4.html
-- https://web.archive.org/web/20200220213312/http://www.ph-online.net/html/ph_mixapplist.html
-- NX menu and patch notes: https://youtu.be/o9JSeekXD0c
-- Korean titles and NX difficulty scale: https://m.namu.moe/w/펌프%20잇%20업%20NX
-- World Tour: https://github.com/pumpitupdev/piu-game-docs/blob/main/game/18-nx.md
-- Chart credits: https://www.youtube.com/@vkimroyal, BOSS_PIUVN and https://m.blog.naver.com/pumpddr1/220106010463
-- Chart revisions: https://youtu.be/UFcQ6cNXGcQ and https://youtu.be/XCsVo9jv5FY
-- NX Hard ratings: https://youtu.be/OrQMwB1p1T8 and https://youtu.be/B3ljwoRqHhw
-- Arch of Darkness Freestyle and BanYa-P Classic Remix BPM: https://youtu.be/mH_K9DeAkeg and https://youtu.be/T7iYyeS_W7U
-- 2nd Hidden Remix early history: https://m.namu.moe/w/클론%26젝스키스%20리믹스
-- Early Double and Exceed 2 Freestyle: https://youtu.be/K_UYkMM8-mA
-- O.B.G. and Perfect Collection: https://youtu.be/030-L8fexLY and https://youtu.be/27VeBJbOEw8
-- Exceed 2 Nightmare unlock: https://github.com/pumpitupdev/piu-game-docs/blob/main/game/16-exc2.md
-- Apply once after 01: sqlite3 -bail DATABASE < FILE

BEGIN IMMEDIATE;

CREATE TEMP TABLE _nx_release(key TEXT PRIMARY KEY, mixTitle TEXT NOT NULL, versionTitle TEXT NOT NULL);
INSERT INTO _nx_release VALUES
    ('2nd',        '2nd Ultimate Remix',         'default'),
    ('3rd',        '3rd O.B.G',                  'default'),
    ('Collection', 'The Collection',             'default'),
    ('Extra',      'Extra',                      'default'),
    ('Premiere',   'The Premiere',               'default'),
    ('PREX',       'The Prex',                   'default'),
    ('Rebirth',    'The Rebirth',                'default'),
    ('Premiere 2', 'The Premiere 2',             'default'),
    ('PREX 2',     'The Prex 2',                 'default'),
    ('Premiere 3', 'The Premiere 3',             'default'),
    ('PREX 3',     'The Prex 3',                 'default'),
    ('Exceed',     'Exceed',                     'default'),
    ('Exceed 2',   'Exceed 2',                   'default'),
    ('Zero',       'Zero',                       'default'),
    ('NX',         'NX / New Xenesis',           '1.05'),
    ('NX 1.08',    'NX / New Xenesis',           '1.08'),
    ('NX2',        'NX2 / Next Xenesis',         'default');

CREATE TEMP TABLE _nx_chain AS
WITH RECURSIVE ancestors(versionId, parentVersionId, depth) AS (
    SELECT v.versionId, v.parentVersionId, 0
    FROM version v JOIN mix m USING (mixId)
    WHERE m.internalTitle = 'NX2 / Next Xenesis' AND v.internalTitle = 'default'
    UNION ALL
    SELECT v.versionId, v.parentVersionId, a.depth + 1
    FROM ancestors a JOIN version v ON v.versionId = a.parentVersionId
)
SELECT versionId, -depth AS position FROM ancestors;

CREATE TEMP TABLE _nx_version(key TEXT PRIMARY KEY, versionId INTEGER NOT NULL, position INTEGER NOT NULL);
INSERT OR ROLLBACK INTO _nx_version
SELECT r.key, v.versionId, c.position
FROM _nx_release r
LEFT JOIN mix m ON m.internalTitle = r.mixTitle
LEFT JOIN version v ON v.mixId = m.mixId AND v.internalTitle = r.versionTitle
LEFT JOIN _nx_chain c USING (versionId);

CREATE TEMP TABLE _nx_track(
    code TEXT PRIMARY KEY, title TEXT NOT NULL, cutTitle TEXT NOT NULL,
    categoryTitle TEXT NOT NULL, bpm REAL NOT NULL, debut TEXT NOT NULL,
    artists TEXT NOT NULL
);
INSERT INTO _nx_track VALUES
    ('208',  'Fighting Spirits',       'Arcade', 'K-POP',        98,   '2nd',        '["H.O.T."]'),
    ('313',  'Love Song',              'Arcade', 'K-POP',       118,   '3rd',        '["Yu Seung Jun"]'),
    ('805',  'Clap Your Hands',        'Arcade', 'WORLD MUSIC', 127,   'Premiere 3', '["Scoop feat. Joyce Lyle"]'),
    ('806',  'Conga',                  'Arcade', 'WORLD MUSIC', 124,   'Premiere 3', '["Queen Latin"]'),
    ('809',  'Eres Para Mi',           'Arcade', 'WORLD MUSIC', 128,   'Premiere 3', '["Mozquito"]'),
    ('814',  'Join the Party',         'Arcade', 'WORLD MUSIC', 131,   'Premiere 3', '["Gans"]'),
    ('818',  'Mexi Mexi',              'Arcade', 'WORLD MUSIC', 138,   'Premiere 3', '["Mozquito"]'),
    ('915',  'Loner',                  'Arcade', 'K-POP',       155,   'Extra',      '["T.T.Ma"]'),
    ('A09',  'Shake That Bootie',      'Arcade', 'K-POP',       145,   'Exceed',     '["OneTwo"]'),
    ('A10',  'Valenti',                'Arcade', 'K-POP',       104,   'Exceed',     '["BoA"]'),
    ('A14',  'Kiss Me',                'Arcade', 'WORLD MUSIC', 126,   'Exceed',     '["Debbie Scott"]'),
    ('A19',  'One Love',               'Arcade', 'K-POP',        98,   'Exceed',     '["S''Max"]'),
    ('A22',  'Fiesta',                 'Arcade', 'WORLD MUSIC', 140,   'Exceed',     '["El Cuba"]'),
    ('B11',  'Foxy Lady',              'Arcade', 'K-POP',       130,   'Exceed 2',   '["Harisu"]'),
    ('B12',  'Too Late',               'Arcade', 'K-POP',        97.1, 'Exceed 2',   '["Shyne"]'),
    ('B14',  'Huu Yah Yeah',           'Arcade', 'K-POP',       110,   'Exceed 2',   '["Y*Me"]'),
    ('B15',  'We Don''t Stop',         'Arcade', 'K-POP',       100,   'Exceed 2',   '["Asoto Union"]'),
    ('C21',  'I Love You Baby',        'Arcade', 'WORLD MUSIC', 100,   'Zero',       '["Pandera"]'),
    ('C22',  'Up Up',                  'Arcade', 'WORLD MUSIC', 135,   'Zero',       '["Cachy Huang"]'),
    ('D37',  'Chicago Club Mix',       'Remix',  'WORLD MUSIC', 112,   'NX',         '["DVS","Sam-I-Am","Andrew Kim","Gyfted"]'),
    ('DB31', 'Exceed 2 Diva''s Remix', 'Remix',  'K-POP',       110,   'Exceed 2',   '["BoA","Shyne","Y*Me"]'),
    ('DC43', 'K-House Mix Vol. 1',     'Remix',  'K-POP',       136,   'Zero',       '["Turtles","Cho PD","Harisu","Jang Yoon Jung"]');

-- Pump Haven H2 uses the early codes; H3 uses the NX codes.
CREATE TEMP TABLE _nx_early_code(code TEXT PRIMARY KEY, earlyCode TEXT NOT NULL UNIQUE);
INSERT INTO _nx_early_code VALUES
    ('DB31', 'B31'),
    ('DC43', 'C43');

CREATE TEMP TABLE _nx_db54_code(
    gameIdentifier TEXT NOT NULL, versionKey TEXT NOT NULL, operationTitle TEXT NOT NULL,
    PRIMARY KEY (gameIdentifier, versionKey)
);
INSERT INTO _nx_db54_code VALUES
    ('225', '2nd',      'INSERT'),
    ('225', 'Extra',    'DELETE'),
    ('B54', 'Exceed 2', 'INSERT'),
    ('B54', 'NX',       'DELETE');

CREATE TEMP TABLE _nx_guard(missingPrerequisite INTEGER NOT NULL, duplicateCode INTEGER NOT NULL);
CREATE TEMP TRIGGER _nx_stop BEFORE INSERT ON _nx_guard
BEGIN
    SELECT RAISE(ROLLBACK, 'NX backfill: apply iteration 01 first') WHERE NEW.missingPrerequisite;
    SELECT RAISE(ROLLBACK, 'NX backfill: song codes already exist; use the previous database') WHERE NEW.duplicateCode;
END;
INSERT INTO _nx_guard
SELECT NOT EXISTS (SELECT 1 FROM label WHERE internalTitle = 'CHINA EXCLUSIVE')
       OR NOT EXISTS (SELECT 1 FROM songGameIdentifier WHERE gameIdentifier = 'E92'),
       EXISTS (
           SELECT 1 FROM songGameIdentifier g
           WHERE upper(g.gameIdentifier) IN (
               SELECT code FROM _nx_track
               UNION ALL
               SELECT earlyCode FROM _nx_early_code
               UNION
               SELECT gameIdentifier FROM _nx_db54_code
           )
       );
DROP TABLE _nx_guard;

CREATE TEMP VIEW _nx_credits AS
SELECT t.code, j.value AS title, j.key AS creditOrder,
       CASE WHEN j.key = 0 THEN '' WHEN j.key = 1 AND json_array_length(t.artists) = 3
            THEN '/' ELSE '&' END AS prefix
FROM _nx_track t, json_each(t.artists) j;

CREATE TEMP TABLE _nx_history(
    code TEXT NOT NULL, versionKey TEXT NOT NULL, operationTitle TEXT NOT NULL,
    description TEXT, PRIMARY KEY (code, versionKey)
);
INSERT INTO _nx_history
SELECT code, debut, 'INSERT', NULL FROM _nx_track;

INSERT INTO _nx_history VALUES
    ('208', '3rd',        'DELETE', NULL),
    ('208', 'Collection', 'REVIVE', NULL),
    ('208', 'Rebirth',    'DELETE', NULL),
    ('208', 'PREX 2',     'REVIVE', NULL),
    ('208', 'Premiere 3', 'DELETE', NULL),
    ('208', 'Exceed',     'REVIVE', NULL),
    ('313', 'Rebirth',    'DELETE', NULL),
    ('313', 'Premiere 2', 'REVIVE', NULL),
    ('313', 'Premiere 3', 'DELETE', NULL),
    ('313', 'Exceed 2',   'REVIVE', NULL),
    ('915', 'Premiere',   'DELETE', NULL),
    ('915', 'PREX',       'REVIVE', NULL),
    ('915', 'Rebirth',    'DELETE', NULL),
    ('915', 'PREX 2',     'REVIVE', NULL),
    ('915', 'Premiere 3', 'DELETE', NULL),
    ('915', 'PREX 3',     'REVIVE', NULL);

INSERT INTO _nx_history
SELECT code, CASE WHEN code IN ('208', 'A10') THEN 'NX 1.08' ELSE 'NX2' END, 'DELETE',
       CASE code WHEN 'A14' THEN 'NX2: Training Station only'
                 WHEN 'D37' THEN 'NX2: WorldMax only' END
FROM _nx_track;

CREATE TEMP TABLE _nx_snapshot(
    code TEXT NOT NULL, versionKey TEXT NOT NULL,
    normal TEXT, hard TEXT, crazy TEXT, freestyle TEXT, nightmare TEXT,
    anotherCrazy TEXT, anotherNightmare TEXT,
    PRIMARY KEY (code, versionKey)
);
-- The early Pump Haven table groups ratings by mode; PREX 3 has separate C/FS/NM columns.
INSERT INTO _nx_snapshot (code, versionKey, normal, hard, crazy, freestyle, nightmare) VALUES
    ('208',  '2nd',           3, NULL, NULL,    5, NULL),
    ('313',  '3rd',           2,    3, NULL,    4, NULL),
    ('805',  'Premiere 3',    2,    4,    6,    6, NULL),
    ('806',  'Premiere 3',    4,    6,    9,    6, NULL),
    ('809',  'Premiere 3',    2,    5,    9,    7, NULL),
    ('814',  'Premiere 3',    2,    3,    4,    4, NULL),
    ('818',  'Premiere 3',    4,    6,    7,    6, NULL),
    ('915',  'Extra',      NULL,    8,    5,    9, NULL),
    ('805',  'PREX 3',        2,    4,    6,    6, '??'),
    ('806',  'PREX 3',        4,    6,    9,    6, NULL),
    ('809',  'PREX 3',        2,    5,    9,    7, NULL),
    ('814',  'PREX 3',        2,    3,    4,    5, '??'),
    ('818',  'PREX 3',        4,    6,    7,    6, NULL),
    ('208',  'Exceed',        3, NULL, NULL,    5, NULL),
    ('805',  'Exceed',        2,    5,    9,    6,   14),
    ('806',  'Exceed',        2,    5,   12,    6, NULL),
    ('809',  'Exceed',        2,    4,   11,    6, NULL),
    ('814',  'Exceed',        1,    5,   11,    5,   14),
    ('818',  'Exceed',        3,    6,   13,    5, NULL),
    ('915',  'Exceed',     NULL,    6,   10,    6, NULL),
    ('A09',  'Exceed',        3,    5,   12,    6,   16),
    ('A10',  'Exceed',        2,    4,   12,    5,   13),
    ('A14',  'Exceed',        2,    4,    8,    5,   10),
    ('A19',  'Exceed',        2,    5,    7,    4,   11),
    ('A22',  'Exceed',        2,    5,   12,    4,   11),
    ('208',  'Exceed 2',      2, NULL, NULL,    5, NULL),
    ('313',  'Exceed 2',      1,    4,    9,    4,   11),
    ('805',  'Exceed 2',      2,    5,    9,    5,   14),
    ('806',  'Exceed 2',      4,    5,   12,    7,   15),
    ('809',  'Exceed 2',      2,    5,   11,    7, NULL),
    ('814',  'Exceed 2',      2,    5,   11,    5,   13),
    ('818',  'Exceed 2',      3,    6,   11,    5, NULL),
    ('915',  'Exceed 2',   NULL,    6,   10,    7, NULL),
    ('A09',  'Exceed 2',      3,    6,   13,    6,   16),
    ('A10',  'Exceed 2',      2,    4,    9,    4,   11),
    ('A14',  'Exceed 2',      1,    5,   12,    5,   14),
    ('A19',  'Exceed 2',      2,    5,    8,    4,   11),
    ('A22',  'Exceed 2',      2,    7,    8,    5,   10),
    ('B11',  'Exceed 2',      3,    6,   13,    5,   15),
    ('B12',  'Exceed 2',      2,    5,   11,    5,   12),
    ('B14',  'Exceed 2',      3,    6,   12,    7,   14),
    ('B15',  'Exceed 2',      3,    6,    9,    5,   10),
    ('DB31', 'Exceed 2',   NULL,    7,   11,    8, NULL),
    ('805',  'Zero',          2,    5,    9,    5,   11),
    ('B12',  'Zero',          3,    5, NULL,    5, NULL),
    ('C21',  'Zero',          3,    5,   12,    5,   15),
    ('C22',  'Zero',          3,    4,    9,    4,   10),
    ('DC43', 'Zero',       NULL,    6,   12,    5, NULL);

-- Use a sourced numeric rating for one skull (15/16), or 15 when only the icon is known.
INSERT INTO _nx_snapshot
    (code, versionKey, normal, hard, crazy, freestyle, nightmare, anotherCrazy, anotherNightmare)
VALUES
    ('814',  'Zero',   2,    5,   11,    5,   13, NULL, '??'),
    ('818',  'Zero',   3,    6,   11,    5, NULL, NULL, '??'),
    ('208',  'NX',     2, NULL, NULL,    5, NULL,   13,   15),
    ('313',  'NX',     2,    4,   10,    4,   11, NULL, NULL),
    ('805',  'NX',     3,    6,   10,    5,   14, NULL, NULL),
    ('806',  'NX',     3,    6,   14,    8,   16, NULL, NULL),
    ('809',  'NX',     2,    5,   13,    8, NULL, NULL, NULL),
    ('814',  'NX',     3,    6,   13,    5,   14, NULL,   18),
    ('818',  'NX',     4,    7,   12,    7, NULL, NULL,   15),
    ('915',  'NX',  NULL,    8,   13,    6, NULL, NULL, NULL),
    ('A09',  'NX',     3,    6,   14,    6,   16, NULL, NULL),
    ('A10',  'NX',     2,    4,   11,    4,   13, NULL, NULL),
    ('A14',  'NX',     1,    5,   13,    6,   15, NULL,   16),
    ('A19',  'NX',     2,    5,    9,    4,   10, NULL, NULL),
    ('A22',  'NX',     4,    7,   11,    6,   13, NULL, NULL),
    ('B11',  'NX',     3,    5,   12,    5,   13, NULL, NULL),
    ('B12',  'NX',     3,    4, NULL,    5, NULL, NULL, NULL),
    ('B14',  'NX',     3,    6,   13,    6,   13, NULL, NULL),
    ('B15',  'NX',     2,    5,   10,    4,   11, NULL, NULL),
    ('C21',  'NX',     3,    5,   11,    5,   13, NULL, NULL),
    ('C22',  'NX',     3,    4,   10,    4,   11, NULL, NULL),
    ('D37',  'NX',  NULL,   10,   15,   11,   17, NULL, NULL),
    ('DB31', 'NX',  NULL,    8,   11,    9, NULL, NULL, NULL),
    ('DC43', 'NX',  NULL,    7,   13,    6, NULL, NULL, NULL);

CREATE TEMP TABLE _nx_slot(key TEXT PRIMARY KEY, labelTitle TEXT NOT NULL, modeTitle TEXT NOT NULL, another INTEGER NOT NULL);
INSERT INTO _nx_slot VALUES
    ('N',  'NORMAL',    'Single', 0),
    ('H',  'HARD',      'Single', 0),
    ('C',  'CRAZY',     'Single', 0),
    ('C2', 'CRAZY',     'Single', 0),
    ('FS', 'FREESTYLE', 'Double', 0),
    ('NM', 'NIGHTMARE', 'Double', 0),
    ('NM2','NIGHTMARE', 'Double', 0),
    ('AC', 'CRAZY',     'Single', 1),
    ('AM', 'NIGHTMARE', 'Double', 1);

CREATE TEMP VIEW _nx_observed AS
SELECT x.code, x.versionKey,
       CASE WHEN x.code = '814' AND x.key = 'C' AND x.versionKey <> 'Premiere 3' THEN 'C2'
            WHEN x.code = 'A19' AND x.key = 'NM' AND x.versionKey <> 'Exceed' THEN 'NM2'
            ELSE x.key END AS slot,
       CASE WHEN x.level = '??' THEN '??' ELSE printf('%02d', CAST(x.level AS INTEGER)) END AS difficultyTitle
FROM (
    SELECT *, CASE key
        WHEN 'N' THEN normal WHEN 'H' THEN hard WHEN 'C' THEN crazy
        WHEN 'FS' THEN freestyle WHEN 'NM' THEN nightmare
        WHEN 'AC' THEN anotherCrazy WHEN 'AM' THEN anotherNightmare
    END AS level
    FROM _nx_snapshot CROSS JOIN _nx_slot
) x
WHERE x.level IS NOT NULL;

CREATE TEMP TABLE _nx_chart_event AS
WITH states AS (
    SELECT t.code, c.versionId, c.position,
           (SELECT h.operationTitle FROM _nx_history h JOIN _nx_version v ON v.key = h.versionKey
            WHERE h.code = t.code AND v.position <= c.position ORDER BY v.position DESC LIMIT 1) AS operationTitle,
           (SELECT s.versionKey FROM _nx_snapshot s JOIN _nx_version v ON v.key = s.versionKey
            WHERE s.code = t.code AND v.position <= c.position ORDER BY v.position DESC LIMIT 1) AS snapshot
    FROM _nx_track t CROSS JOIN _nx_chain c
), ratings AS (
    SELECT s.code, s.versionId, s.position, k.key AS slot, o.difficultyTitle
    FROM states s CROSS JOIN _nx_slot k
    LEFT JOIN _nx_observed o ON o.code = s.code AND o.versionKey = s.snapshot AND o.slot = k.key
                             AND s.operationTitle IN ('INSERT', 'REVIVE')
), transitions AS (
    SELECT *,
           lag(difficultyTitle) OVER (PARTITION BY code, slot ORDER BY position) AS previous,
           count(difficultyTitle) OVER (PARTITION BY code, slot ORDER BY position
                                        ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) AS seen
    FROM ratings
)
SELECT code, slot, versionId,
       CASE WHEN difficultyTitle IS NULL THEN 'DELETE'
            WHEN previous IS NULL THEN CASE WHEN seen = 0 THEN 'INSERT' ELSE 'REVIVE' END END AS operationTitle,
       difficultyTitle
FROM transitions
WHERE difficultyTitle IS NOT previous;

CREATE TEMP VIEW _nx_chart_keys AS
SELECT e.code, e.slot, e.versionId, k.labelTitle, k.modeTitle, k.another
FROM _nx_chart_event e JOIN _nx_slot k ON k.key = e.slot WHERE e.operationTitle = 'INSERT';

CREATE TEMP TABLE _nx_unlock(
    code TEXT NOT NULL, slot TEXT NOT NULL, mission TEXT NOT NULL,
    PRIMARY KEY (code, slot)
);
INSERT INTO _nx_unlock VALUES
    ('208', 'AC', 'N-11 Santo Domingo'),
    ('208', 'AM', 'N-11 Santo Domingo'),
    ('A14', 'AM', 'E-04 Berlin'),
    ('D37', 'H',  'S-05 La Paz'),
    ('D37', 'C',  'S-05 La Paz'),
    ('D37', 'FS', 'S-05 La Paz'),
    ('D37', 'NM', 'S-05 La Paz');

CREATE TEMP VIEW _nx_chart_tags AS
SELECT code, slot, versionId, labelTitle, 'INSERT' AS operationTitle FROM _nx_chart_keys
UNION ALL
SELECT code, slot, versionId, 'ANOTHER', 'INSERT' FROM _nx_chart_keys WHERE another
UNION ALL
SELECT u.code, u.slot, v.versionId, 'UNLOCK REQUIRED', 'INSERT'
FROM _nx_unlock u CROSS JOIN _nx_version v WHERE v.key = 'NX'
UNION ALL
SELECT u.code, u.slot, v.versionId, 'UNLOCK REQUIRED', 'DELETE'
FROM _nx_unlock u JOIN _nx_history h USING (code) JOIN _nx_version v ON v.key = h.versionKey
WHERE v.key IN ('NX 1.08', 'NX2') AND h.operationTitle = 'DELETE';

CREATE TEMP TABLE _nx_title(code TEXT NOT NULL, languageTitle TEXT NOT NULL, title TEXT NOT NULL,
                           PRIMARY KEY (code, languageTitle));
INSERT INTO _nx_title SELECT code, 'English', title FROM _nx_track;
-- Korean spellings for World Music tracks:
-- https://ko.wikipedia.org/wiki/펌프_잇_업_익시드
-- https://ko.wikipedia.org/wiki/펌프_잇_업_제로
INSERT INTO _nx_title VALUES
    ('208',  'Korean', '투지'),
    ('313',  'Korean', '연가'),
    ('805',  'Korean', '클랩 유어 핸즈'),
    ('806',  'Korean', '콩가'),
    ('809',  'Korean', '에레스 파라 미'),
    ('814',  'Korean', '조인 더 파티'),
    ('818',  'Korean', '멕시 멕시'),
    ('915',  'Korean', '론너'),
    ('A09',  'Korean', '자, 엉덩이'),
    ('A10',  'Korean', '발렌티'),
    ('A14',  'Korean', '키스 미'),
    ('A19',  'Korean', '원 러브'),
    ('A22',  'Korean', '피에스타'),
    ('B11',  'Korean', '폭시 레이디'),
    ('B12',  'Korean', '투 레잇'),
    ('B14',  'Korean', '후야예'),
    ('B15',  'Korean', '위 돈 스탑'),
    ('C21',  'Korean', 'I 러브 유 베이비'),
    ('C22',  'Korean', '업 업'),
    ('D37',  'Korean', '시카고 클럽 믹스'),
    ('DB31', 'Korean', '익시드2 디바 리믹스'),
    ('DC43', 'Korean', '가요 하우스 믹스');

CREATE TEMP TABLE _nx_song_ids AS
SELECT t.*, c.cutId, cat.categoryId, v.versionId AS debutVersionId,
       (SELECT max(songId) FROM song) + row_number() OVER (ORDER BY t.code) AS songId
FROM _nx_track t
LEFT JOIN cut c ON c.internalTitle = t.cutTitle
LEFT JOIN category cat ON cat.internalTitle = t.categoryTitle
LEFT JOIN _nx_version v ON v.key = t.debut;

INSERT INTO artist (artistId, internalTitle)
SELECT (SELECT max(artistId) FROM artist) + row_number() OVER (ORDER BY x.title), x.title
FROM (SELECT DISTINCT title FROM _nx_credits) x
WHERE NOT EXISTS (SELECT 1 FROM artist WHERE lower(internalTitle) = lower(x.title));

INSERT INTO song (songId, cutId, internalTitle)
SELECT songId, cutId, title FROM _nx_song_ids;

INSERT INTO songArtist (songId, artistId, sortOrder, prefix)
SELECT t.songId, a.artistId, c.creditOrder, c.prefix
FROM _nx_song_ids t JOIN _nx_credits c USING (code)
LEFT JOIN artist a ON lower(a.internalTitle) = lower(c.title);

INSERT INTO songGameIdentifier (songGameIdentifierId, songId, gameIdentifier)
SELECT (SELECT max(songGameIdentifierId) FROM songGameIdentifier)
       + row_number() OVER (ORDER BY code), songId, code
FROM _nx_song_ids;

INSERT INTO songGameIdentifierVersion (songGameIdentifierId, versionId, operationId, internalDescription)
SELECT g.songGameIdentifierId,
       CASE WHEN e.code IS NULL THEN t.debutVersionId ELSE v.versionId END,
       o.operationId, NULL
FROM _nx_song_ids t JOIN songGameIdentifier g ON g.songId = t.songId AND g.gameIdentifier = t.code
LEFT JOIN _nx_early_code e USING (code)
JOIN _nx_version v ON v.key = 'NX'
LEFT JOIN operation o ON o.internalTitle = 'INSERT';

INSERT INTO songGameIdentifier (songGameIdentifierId, songId, gameIdentifier)
SELECT (SELECT max(songGameIdentifierId) FROM songGameIdentifier)
       + row_number() OVER (ORDER BY e.earlyCode), t.songId, e.earlyCode
FROM _nx_song_ids t JOIN _nx_early_code e USING (code);

INSERT INTO songGameIdentifierVersion (songGameIdentifierId, versionId, operationId, internalDescription)
SELECT g.songGameIdentifierId, t.debutVersionId, o.operationId, NULL
FROM _nx_song_ids t JOIN _nx_early_code e USING (code)
JOIN songGameIdentifier g ON g.songId = t.songId AND g.gameIdentifier = e.earlyCode
JOIN operation o ON o.internalTitle = 'INSERT'
UNION ALL
SELECT g.songGameIdentifierId, v.versionId, o.operationId, NULL
FROM _nx_song_ids t JOIN _nx_early_code e USING (code)
JOIN songGameIdentifier g ON g.songId = t.songId AND g.gameIdentifier = e.earlyCode
JOIN _nx_version v ON v.key = 'NX'
JOIN operation o ON o.internalTitle = 'DELETE';

INSERT INTO songCategory (songCategoryId, songId, categoryId)
SELECT (SELECT max(songCategoryId) FROM songCategory)
       + row_number() OVER (ORDER BY code), songId, categoryId
FROM _nx_song_ids;

INSERT INTO songCategoryVersion (songCategoryId, songId, versionId)
SELECT sc.songCategoryId, t.songId, t.debutVersionId
FROM _nx_song_ids t JOIN songCategory sc USING (songId);

INSERT INTO songBpm (songBpmId, songId, bpmMin, bpmMax)
SELECT (SELECT max(songBpmId) FROM songBpm) + row_number() OVER (ORDER BY code),
       songId, bpm, CASE WHEN code = 'C22' THEN 540 ELSE bpm END
FROM _nx_song_ids;

INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT sb.songBpmId, t.songId, t.debutVersionId
FROM _nx_song_ids t JOIN songBpm sb USING (songId);

INSERT INTO songTitle (songTitleId, songId, languageId, title)
SELECT (SELECT max(songTitleId) FROM songTitle)
       + row_number() OVER (ORDER BY t.code, st.languageTitle), t.songId, l.languageId, st.title
FROM _nx_song_ids t JOIN _nx_title st USING (code)
LEFT JOIN language l ON l.internalTitle = st.languageTitle;

INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT st.songTitleId, t.songId, st.languageId, t.debutVersionId
FROM _nx_song_ids t JOIN songTitle st USING (songId);

-- 208.png belongs to MATADOR.
INSERT INTO songCard (songCardId, songId, path, sortOrder)
SELECT (SELECT max(songCardId) FROM songCard)
       + row_number() OVER (ORDER BY code), songId,
       '/img/card/' || CASE WHEN code = '208' THEN 'NX_Fighting_Spirits' ELSE code END || '.png', 0
FROM _nx_song_ids;

INSERT INTO songCardVersion (songCardId, versionId, operationId, internalDescription)
SELECT c.songCardId, t.debutVersionId, o.operationId, NULL
FROM _nx_song_ids t JOIN songCard c USING (songId)
LEFT JOIN operation o ON o.internalTitle = 'INSERT';

INSERT INTO songVersion (songId, versionId, operationId, internalDescription)
SELECT t.songId, v.versionId, o.operationId, h.description
FROM _nx_song_ids t JOIN _nx_history h USING (code)
LEFT JOIN _nx_version v ON v.key = h.versionKey
LEFT JOIN operation o ON o.internalTitle = h.operationTitle;

CREATE TEMP TABLE _nx_chart_ids AS
SELECT k.code, k.slot, k.modeTitle, t.songId,
       (SELECT max(chartId) FROM chart) + row_number() OVER (ORDER BY k.code, k.slot) AS chartId
FROM _nx_chart_keys k JOIN _nx_song_ids t USING (code);

INSERT INTO chart (chartId, songId)
SELECT chartId, songId FROM _nx_chart_ids;

WITH credits(code, stepmakerTitle, slots) AS (
    VALUES
        ('818',  'AHGOO',    '["AM"]'),
        ('B15',  'JKD',      '["N","H","C","FS","NM"]'),
        ('C21',  'YASANGMA', '["N","H","C","FS","NM"]'),
        -- Explicit ANDAMIRO credits from the source descriptions.
        ('208',  'ANDAMIRO', '["AC","AM"]'),
        ('806',  'ANDAMIRO', '["C","NM"]'),
        ('814',  'ANDAMIRO', '["C","C2","AM"]'),
        ('818',  'ANDAMIRO', '["C"]'),
        ('A09',  'ANDAMIRO', '["C","NM"]'),
        ('A10',  'ANDAMIRO', '["C","NM"]'),
        ('A14',  'ANDAMIRO', '["C","NM","AM"]'),
        ('A19',  'ANDAMIRO', '["NM2"]'),
        ('B11',  'ANDAMIRO', '["C","NM"]'),
        ('B12',  'ANDAMIRO', '["C","NM"]'),
        ('B14',  'ANDAMIRO', '["C","NM"]'),
        ('D37',  'ANDAMIRO', '["H","C","FS","NM"]'),
        -- Use ANDAMIRO as the fallback where no source credits the chart.
        ('208',  'ANDAMIRO', '["N","FS"]'),
        ('313',  'ANDAMIRO', '["N","H","C","FS","NM"]'),
        ('805',  'ANDAMIRO', '["N","H","C","FS","NM"]'),
        ('806',  'ANDAMIRO', '["N","H","FS"]'),
        ('809',  'ANDAMIRO', '["N","H","C","FS"]'),
        ('814',  'ANDAMIRO', '["N","H","FS","NM"]'),
        ('818',  'ANDAMIRO', '["N","H","FS"]'),
        ('915',  'ANDAMIRO', '["H","C","FS"]'),
        ('A09',  'ANDAMIRO', '["N","H","FS"]'),
        ('A10',  'ANDAMIRO', '["N","H","FS"]'),
        ('A14',  'ANDAMIRO', '["N","H","FS"]'),
        ('A19',  'ANDAMIRO', '["N","H","C","FS","NM"]'),
        ('A22',  'ANDAMIRO', '["N","H","C","FS","NM"]'),
        ('B11',  'ANDAMIRO', '["N","H","FS"]'),
        ('B12',  'ANDAMIRO', '["N","H","FS"]'),
        ('B14',  'ANDAMIRO', '["N","H","FS"]'),
        ('C22',  'ANDAMIRO', '["N","H","C","FS","NM"]'),
        ('DB31', 'ANDAMIRO', '["H","C","FS"]'),
        ('DC43', 'ANDAMIRO', '["H","C","FS"]')
)
INSERT OR ROLLBACK INTO chartStepmaker (chartId, stepmakerId, sortOrder, prefix)
SELECT c.chartId, s.stepmakerId, 0, ''
FROM credits x
CROSS JOIN json_each(x.slots) j
LEFT JOIN _nx_chart_ids c ON c.code = x.code AND c.slot = j.value
LEFT JOIN stepmaker s ON s.internalTitle = x.stepmakerTitle;

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, e.versionId, o.operationId,
       CASE WHEN v.key = 'NX' AND e.operationTitle = 'INSERT' AND u.mission IS NOT NULL
            THEN 'Unlock condition: Clear [' || u.mission || '] in World Tour.' END
FROM _nx_chart_ids c JOIN _nx_chart_event e USING (code, slot)
LEFT JOIN _nx_version v USING (versionId)
LEFT JOIN _nx_unlock u USING (code, slot)
LEFT JOIN operation o ON o.internalTitle = e.operationTitle
WHERE e.operationTitle IS NOT NULL;

INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating)
       + row_number() OVER (ORDER BY x.chartId, x.difficultyTitle), x.chartId, m.modeId, d.difficultyId
FROM (
    SELECT DISTINCT c.chartId, c.modeTitle, e.difficultyTitle
    FROM _nx_chart_ids c JOIN _nx_chart_event e USING (code, slot)
    WHERE e.difficultyTitle IS NOT NULL
) x
LEFT JOIN mode m ON m.internalTitle = x.modeTitle
LEFT JOIN difficulty d ON d.internalTitle = x.difficultyTitle;

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT r.chartRatingId, c.chartId, e.versionId
FROM _nx_chart_ids c JOIN _nx_chart_event e USING (code, slot)
JOIN mode m ON m.internalTitle = c.modeTitle
JOIN difficulty d ON d.internalTitle = e.difficultyTitle
JOIN chartRating r ON r.chartId = c.chartId AND r.modeId = m.modeId AND r.difficultyId = d.difficultyId;

INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT max(chartLabelId) FROM chartLabel)
       + row_number() OVER (ORDER BY x.chartId, x.labelTitle), x.chartId, l.labelId
FROM (
    SELECT DISTINCT c.chartId, t.labelTitle
    FROM _nx_chart_ids c JOIN _nx_chart_tags t USING (code, slot)
) x
LEFT JOIN label l ON l.internalTitle = x.labelTitle;

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT cl.chartLabelId, t.versionId, o.operationId, NULL
FROM _nx_chart_ids c JOIN _nx_chart_tags t USING (code, slot)
JOIN label l ON l.internalTitle = t.labelTitle
JOIN chartLabel cl ON cl.labelId = l.labelId AND cl.chartId = c.chartId
LEFT JOIN operation o ON o.internalTitle = t.operationTitle;

-- Existing charts: restore NX ratings and labels without creating new chart IDs.
CREATE TEMP TABLE _nx_chart_fix(
    code TEXT NOT NULL, slot TEXT NOT NULL, chartId INTEGER NOT NULL UNIQUE,
    labelTitle TEXT NOT NULL, modeId INTEGER NOT NULL, sourceRatingId INTEGER NOT NULL,
    difficultyTitle TEXT NOT NULL, replaceRating INTEGER NOT NULL,
    addLabel INTEGER NOT NULL, keepNextRating INTEGER NOT NULL,
    PRIMARY KEY (code, slot)
);
WITH fixes(code, slot, sourceLevel, targetLevel, replaceRating, addLabel, keepNextRating) AS (
    VALUES
        ('212',  'H',  '06', '06', 0, 0, 0),
        ('B13',  'N',  '03', '03', 0, 1, 0),
        ('B13',  'H',  '07', '07', 0, 1, 0),
        ('B13',  'C',  '16', '16', 0, 1, 0),
        ('B13',  'FS', '07', '07', 0, 1, 0),
        ('B13',  'NM', '18', '18', 0, 1, 0),
        ('D12',  'N',  '03', '03', 0, 1, 0),
        ('D12',  'H',  '05', '05', 0, 1, 0),
        ('D12',  'C',  '13', '13', 0, 1, 0),
        ('D12',  'FS', '07', '07', 0, 1, 0),
        ('D12',  'NM', '13', '13', 0, 1, 0),
        ('DB54', 'H',  '10', '10', 0, 0, 0),
        ('DB54', 'C',  '11', '11', 0, 0, 0),
        ('DB54', 'FS', '13', '12', 0, 0, 0),
        ('DB54', 'NM', '16', '17', 0, 0, 0),
        ('736',  'AM', '17', '17', 0, 0, 0),
        ('D02',  'FS', '04', '08', 1, 0, 1),
        ('D03',  'NM', '24', '??', 1, 0, 0),
        ('D30',  'NM', '24', '??', 1, 0, 1),
        ('D30',  'AM', '24', '??', 1, 0, 0),
        ('D35',  'NM', '24', '??', 1, 0, 0),
        ('D14',  'H',  '07', '05', 1, 0, 1),
        ('D17',  'H',  '08', '09', 1, 0, 1)
), matches AS (
    SELECT f.code, f.slot, c.chartId, k.labelTitle, r.modeId, r.chartRatingId
    FROM fixes f JOIN _nx_slot k ON k.key = f.slot
    JOIN songGameIdentifier g ON g.gameIdentifier = f.code
    JOIN chart c USING (songId)
    JOIN chartRating r USING (chartId)
    JOIN mode m ON m.modeId = r.modeId AND m.internalTitle = k.modeTitle
    JOIN difficulty d ON d.difficultyId = r.difficultyId AND d.internalTitle = f.sourceLevel
    JOIN chartLabel cl USING (chartId)
    JOIN label l ON l.labelId = cl.labelId AND l.internalTitle = k.labelTitle
    WHERE k.another = EXISTS (
        SELECT 1 FROM chartLabel a JOIN label al USING (labelId)
        WHERE a.chartId = c.chartId AND al.internalTitle = 'ANOTHER'
    )
)
INSERT OR ROLLBACK INTO _nx_chart_fix
SELECT f.code, f.slot, m.chartId, m.labelTitle, m.modeId, m.chartRatingId,
       f.targetLevel, f.replaceRating, f.addLabel, f.keepNextRating
FROM fixes f LEFT JOIN matches m USING (code, slot);

INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating) + row_number() OVER (ORDER BY f.chartId),
       f.chartId, f.modeId, d.difficultyId
FROM _nx_chart_fix f JOIN difficulty d ON d.internalTitle = f.difficultyTitle
WHERE NOT EXISTS (
    SELECT 1 FROM chartRating r WHERE r.chartId = f.chartId AND r.modeId = f.modeId AND r.difficultyId = d.difficultyId
);

-- Preserve the previously inherited rating from NX2 onward.
INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT f.sourceRatingId, f.chartId, v.versionId
FROM _nx_chart_fix f JOIN _nx_version v ON v.key = 'NX2'
WHERE f.keepNextRating AND NOT EXISTS (
    SELECT 1 FROM chartRatingVersion r WHERE r.chartId = f.chartId AND r.versionId = v.versionId
);

UPDATE chartRatingVersion
SET chartRatingId = (
    SELECT r.chartRatingId
    FROM _nx_chart_fix f JOIN difficulty d ON d.internalTitle = f.difficultyTitle
    JOIN chartRating r ON r.chartId = f.chartId AND r.modeId = f.modeId AND r.difficultyId = d.difficultyId
    WHERE f.chartId = chartRatingVersion.chartId
)
WHERE versionId = (SELECT versionId FROM _nx_version WHERE key = 'NX')
  AND chartId IN (SELECT chartId FROM _nx_chart_fix WHERE replaceRating);

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT r.chartRatingId, f.chartId, v.versionId
FROM _nx_chart_fix f JOIN difficulty d ON d.internalTitle = f.difficultyTitle
JOIN chartRating r ON r.chartId = f.chartId AND r.modeId = f.modeId AND r.difficultyId = d.difficultyId
JOIN _nx_version v ON v.key = 'NX'
WHERE NOT EXISTS (
    SELECT 1 FROM chartRatingVersion e WHERE e.chartId = f.chartId AND e.versionId = v.versionId
);

-- Move the mode labels first added by 01 back to their documented release.
UPDATE chartLabelVersion
SET versionId = (
    SELECT v.versionId
    FROM _nx_chart_fix f JOIN chartLabel cl USING (chartId) JOIN label l USING (labelId)
    JOIN _nx_version v ON v.key = CASE WHEN f.code = 'B13' THEN 'Exceed 2' ELSE 'NX' END
    WHERE f.addLabel AND l.internalTitle = f.labelTitle AND cl.chartLabelId = chartLabelVersion.chartLabelId
)
WHERE versionId = (SELECT versionId FROM _nx_version WHERE key = 'NX2')
  AND chartLabelId IN (
      SELECT cl.chartLabelId
      FROM _nx_chart_fix f JOIN chartLabel cl USING (chartId) JOIN label l USING (labelId)
      WHERE f.addLabel AND l.internalTitle = f.labelTitle
  );

-- Existing ratings before NX. Repeated ratings carry forward to the next release.
CREATE TEMP TABLE _nx_early_rating AS
WITH ratings(code, slot, versionKey, difficultyTitle) AS (
    VALUES
        ('212',  'H',  'Exceed',   '06'),
        ('B13',  'N',  'Exceed 2', '03'),
        ('B13',  'H',  'Exceed 2', '07'),
        ('B13',  'C',  'Exceed 2', '16'),
        ('B13',  'FS', 'Exceed 2', '08'),
        ('B13',  'NM', 'Exceed 2', '18'),
        ('B13',  'C',  'Zero',     '15'),
        ('B13',  'NM', 'Zero',     '17'),
        ('DB54', 'H',  'Exceed 2', '09'),
        ('DB54', 'C',  'Exceed 2', '10'),
        ('DB54', 'FS', 'Exceed 2', '12'),
        ('DB54', 'NM', 'Exceed 2', '??')
)
SELECT f.chartId, f.modeId, d.difficultyId, v.versionId
FROM ratings r JOIN _nx_chart_fix f USING (code, slot)
JOIN difficulty d ON d.internalTitle = r.difficultyTitle
JOIN _nx_version v ON v.key = r.versionKey;

INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating)
       + row_number() OVER (ORDER BY e.chartId, e.difficultyId), e.chartId, e.modeId, e.difficultyId
FROM (SELECT DISTINCT chartId, modeId, difficultyId FROM _nx_early_rating) e
WHERE NOT EXISTS (
    SELECT 1 FROM chartRating r WHERE r.chartId = e.chartId AND r.modeId = e.modeId AND r.difficultyId = e.difficultyId
);

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT r.chartRatingId, e.chartId, e.versionId
FROM _nx_early_rating e JOIN chartRating r USING (chartId, modeId, difficultyId);

-- 2nd Hidden Remix: one song, with different codes in the early and later catalogs.
CREATE TEMP TABLE _nx_db54 AS
SELECT songId FROM songGameIdentifier WHERE gameIdentifier = 'DB54';

WITH events(versionKey, operationTitle, description) AS (
    VALUES
        ('2nd',      'INSERT', 'Unlock condition: Earn an S rank on the first stage in Remix mode.'),
        ('3rd',      'EXISTS', NULL),
        ('Extra',    'DELETE', NULL),
        ('Exceed 2', 'REVIVE', NULL)
)
INSERT INTO songVersion (songId, versionId, operationId, internalDescription)
SELECT s.songId, v.versionId, o.operationId, e.description
FROM _nx_db54 s CROSS JOIN events e
JOIN _nx_version v ON v.key = e.versionKey
JOIN operation o ON o.internalTitle = e.operationTitle;

INSERT INTO songGameIdentifier (songGameIdentifierId, songId, gameIdentifier)
SELECT (SELECT max(songGameIdentifierId) FROM songGameIdentifier)
       + row_number() OVER (ORDER BY c.gameIdentifier), s.songId, c.gameIdentifier
FROM _nx_db54 s CROSS JOIN (SELECT DISTINCT gameIdentifier FROM _nx_db54_code) c;

INSERT INTO songGameIdentifierVersion (songGameIdentifierId, versionId, operationId, internalDescription)
SELECT g.songGameIdentifierId, v.versionId, o.operationId, NULL
FROM _nx_db54_code e JOIN songGameIdentifier g USING (gameIdentifier)
JOIN _nx_db54 s USING (songId)
JOIN _nx_version v ON v.key = e.versionKey
JOIN operation o ON o.internalTitle = e.operationTitle;

-- The original Double returned as Freestyle; there is no equivalent slot match for the original Single.
-- Use the later O.B.G. rating, and keep its regular patterns separate from the 2nd patterns.
-- H1 gives the early R/RD/RC levels as 6; 2nd specifically used 7 for Single and Double.
CREATE TEMP TABLE _nx_db54_early_chart AS
WITH slots(slot, modeTitle) AS (
    VALUES
        ('R',   'Single'),
        ('R2',  'Single'),
        ('RD2', 'Double'),
        ('RC',  'Single')
)
SELECT k.slot, m.modeId, s.songId,
       (SELECT max(chartId) FROM chart) + row_number() OVER (ORDER BY k.slot) AS chartId
FROM slots k CROSS JOIN _nx_db54 s JOIN mode m ON m.internalTitle = k.modeTitle
UNION ALL
SELECT 'FS', f.modeId, s.songId, f.chartId
FROM _nx_chart_fix f CROSS JOIN _nx_db54 s
WHERE f.code = 'DB54' AND f.slot = 'FS';

INSERT INTO chart (chartId, songId)
SELECT chartId, songId FROM _nx_db54_early_chart WHERE slot <> 'FS';

WITH credits(slot, stepmakerTitle) AS (
    VALUES
        -- Keep ANDAMIRO as the fallback where no slot-specific credit is known.
        ('R',   'ANDAMIRO'),
        ('R2',  'ANDAMIRO'),
        ('RD2', 'ANDAMIRO'),
        ('RC',  'ANDAMIRO')
)
INSERT OR ROLLBACK INTO chartStepmaker (chartId, stepmakerId, sortOrder, prefix)
SELECT c.chartId, s.stepmakerId, 0, ''
FROM _nx_db54_early_chart c JOIN credits x USING (slot)
LEFT JOIN stepmaker s ON s.internalTitle = x.stepmakerTitle;

-- The Collection restored the 2nd Single and Double patterns.
CREATE TEMP TABLE _nx_db54_early_event AS
WITH events(slot, versionKey, operationTitle, difficultyTitle) AS (
    VALUES
        ('R',   '2nd',        'INSERT', '07'),
        ('R',   '3rd',        'DELETE', NULL),
        ('R',   'Collection', 'REVIVE', '06'),
        ('R',   'Extra',      'DELETE', NULL),
        ('FS',  '2nd',        'INSERT', '07'),
        ('FS',  '3rd',        'DELETE', NULL),
        ('FS',  'Collection', 'REVIVE', '06'),
        ('FS',  'Extra',      'DELETE', NULL),
        ('R2',  '3rd',        'INSERT', '06'),
        ('R2',  'Collection', 'DELETE', NULL),
        ('RD2', '3rd',        'INSERT', '06'),
        ('RD2', 'Collection', 'DELETE', NULL),
        ('RC',  '3rd',        'INSERT', '06'),
        ('RC',  'Extra',      'DELETE', NULL)
)
SELECT c.chartId, c.modeId, v.versionId, o.operationId, d.difficultyId
FROM events e JOIN _nx_db54_early_chart c USING (slot)
JOIN _nx_version v ON v.key = e.versionKey
JOIN operation o ON o.internalTitle = e.operationTitle
LEFT JOIN difficulty d ON d.internalTitle = e.difficultyTitle;

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT chartId, versionId, operationId, NULL FROM _nx_db54_early_event;

INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating)
       + row_number() OVER (ORDER BY e.chartId, e.difficultyId), e.chartId, e.modeId, e.difficultyId
FROM (SELECT DISTINCT chartId, modeId, difficultyId FROM _nx_db54_early_event WHERE difficultyId IS NOT NULL) e
WHERE NOT EXISTS (
    SELECT 1 FROM chartRating r WHERE r.chartId = e.chartId AND r.modeId = e.modeId AND r.difficultyId = e.difficultyId
);

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT r.chartRatingId, e.chartId, e.versionId
FROM _nx_db54_early_event e JOIN chartRating r USING (chartId, modeId, difficultyId);

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT f.chartId, v.versionId, o.operationId,
       CASE WHEN f.slot = 'NM' THEN 'Unlock condition: In single-player Remix Station, earn an S rank on Diva Remix (Freestyle). The unlock is temporary.' END
FROM _nx_chart_fix f JOIN _nx_version v ON v.key = 'Exceed 2'
JOIN operation o ON o.internalTitle = CASE WHEN f.slot = 'FS' THEN 'REVIVE' ELSE 'INSERT' END
WHERE f.code = 'DB54';

-- The Exceed 2 Nightmare unlock condition no longer applies in Zero.
INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT f.chartId, v.versionId, o.operationId, NULL
FROM _nx_chart_fix f JOIN _nx_version v ON v.key = 'Zero'
JOIN operation o ON o.internalTitle = 'EXISTS'
WHERE f.code = 'DB54' AND f.slot = 'NM';

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT cl.chartLabelId, v.versionId, o.operationId, NULL
FROM _nx_chart_fix f JOIN chartLabel cl USING (chartId)
JOIN label l ON l.labelId = cl.labelId AND l.internalTitle = f.labelTitle
JOIN _nx_version v ON v.key = 'Exceed 2'
JOIN operation o ON o.internalTitle = 'INSERT'
WHERE f.code = 'DB54';

INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT max(chartLabelId) FROM chartLabel) + 1, f.chartId, l.labelId
FROM _nx_chart_fix f JOIN label l ON l.internalTitle = 'UNLOCK REQUIRED'
WHERE f.code = 'DB54' AND f.slot = 'NM';

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT cl.chartLabelId, v.versionId, o.operationId, NULL
FROM _nx_chart_fix f JOIN chartLabel cl USING (chartId)
JOIN label l ON l.labelId = cl.labelId AND l.internalTitle = 'UNLOCK REQUIRED'
JOIN _nx_version v ON v.key IN ('Exceed 2', 'Zero')
JOIN operation o ON o.internalTitle = CASE WHEN v.key = 'Exceed 2' THEN 'INSERT' ELSE 'DELETE' END
WHERE f.code = 'DB54' AND f.slot = 'NM';

CREATE TEMP TABLE _nx_db54_early_tag AS
WITH tags(slot, labelTitle, versionKey, operationTitle) AS (
    VALUES
        ('R',  'UNLOCK REQUIRED', '2nd',   'INSERT'),
        ('R',  'UNLOCK REQUIRED', '3rd',   'DELETE'),
        ('FS', 'UNLOCK REQUIRED', '2nd',   'INSERT'),
        ('FS', 'UNLOCK REQUIRED', '3rd',   'DELETE'),
        ('RC', 'CRAZY',           '3rd',   'INSERT'),
        ('RC', 'CRAZY',           'Extra', 'DELETE')
)
SELECT c.chartId, l.labelId, v.versionId, o.operationId
FROM tags t JOIN _nx_db54_early_chart c USING (slot)
JOIN label l ON l.internalTitle = t.labelTitle
JOIN _nx_version v ON v.key = t.versionKey
JOIN operation o ON o.internalTitle = t.operationTitle;

INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT max(chartLabelId) FROM chartLabel)
       + row_number() OVER (ORDER BY t.chartId, t.labelId), t.chartId, t.labelId
FROM (SELECT DISTINCT chartId, labelId FROM _nx_db54_early_tag) t;

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT l.chartLabelId, t.versionId, t.operationId, NULL
FROM _nx_db54_early_tag t JOIN chartLabel l USING (chartId, labelId);

-- Canon-D Full Song no longer requires the Exceed 2 unlock code in Zero.
INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT e.chartId, v.versionId, o.operationId, NULL
FROM chartVersion e JOIN chart c USING (chartId)
JOIN songGameIdentifier g USING (songId)
JOIN _nx_version ex2 ON ex2.key = 'Exceed 2' AND ex2.versionId = e.versionId
JOIN _nx_version v ON v.key = 'Zero'
JOIN operation o ON o.internalTitle = 'EXISTS'
WHERE g.gameIdentifier = 'B57'
  AND e.internalDescription LIKE 'Unlock condition: enter the code % during song select in Remix station.'
  AND NOT EXISTS (
      SELECT 1 FROM chartVersion z WHERE z.chartId = e.chartId AND z.versionId = v.versionId
  );

INSERT INTO songCategoryVersion (songCategoryId, songId, versionId)
SELECT c.songCategoryId, c.songId, v.versionId
FROM _nx_db54 s JOIN songCategory c USING (songId)
JOIN _nx_version v ON v.key = '2nd';

-- DD01: the three Another charts start in NX 1.08.
CREATE TEMP TABLE _nx_dd01_ids AS
SELECT DISTINCT c.chartId
FROM songGameIdentifier g JOIN chart c USING (songId)
JOIN chartLabel cl USING (chartId) JOIN label l USING (labelId)
JOIN chartLabelVersion lv USING (chartLabelId)
JOIN _nx_version v ON v.key = 'NX' AND v.versionId = lv.versionId
WHERE g.gameIdentifier = 'D01' AND l.internalTitle = 'ANOTHER';

UPDATE chartVersion
SET versionId = (SELECT versionId FROM _nx_version WHERE key = 'NX 1.08')
WHERE versionId = (SELECT versionId FROM _nx_version WHERE key = 'NX')
  AND chartId IN (SELECT chartId FROM _nx_dd01_ids);

UPDATE chartRatingVersion
SET versionId = (SELECT versionId FROM _nx_version WHERE key = 'NX 1.08')
WHERE versionId = (SELECT versionId FROM _nx_version WHERE key = 'NX')
  AND chartId IN (SELECT chartId FROM _nx_dd01_ids);

UPDATE chartLabelVersion
SET versionId = (SELECT versionId FROM _nx_version WHERE key = 'NX 1.08')
WHERE versionId = (SELECT versionId FROM _nx_version WHERE key = 'NX')
  AND chartLabelId IN (SELECT chartLabelId FROM chartLabel JOIN _nx_dd01_ids USING (chartId));

-- Restore known credits for existing songs. Haley is the song title, not a second artist.
WITH credits(code, title) AS (
    VALUES ('D12', 'Apple Jam'),
           ('D25', 'DVS')
)
INSERT INTO artist (artistId, internalTitle)
SELECT (SELECT max(artistId) FROM artist) + row_number() OVER (ORDER BY c.title), c.title
FROM credits c
WHERE NOT EXISTS (SELECT 1 FROM artist a WHERE lower(a.internalTitle) = lower(c.title));

WITH credits(code, title) AS (
    VALUES ('D12', 'Apple Jam'),
           ('D25', 'DVS')
)
INSERT INTO songArtist (songId, artistId, sortOrder, prefix)
SELECT g.songId, a.artistId, 0, ''
FROM credits c JOIN songGameIdentifier g ON g.gameIdentifier = c.code
JOIN artist a ON lower(a.internalTitle) = lower(c.title)
WHERE NOT EXISTS (SELECT 1 FROM songArtist sa WHERE sa.songId = g.songId AND sa.artistId = a.artistId);

DELETE FROM songArtist
WHERE songId = (SELECT songId FROM songGameIdentifier WHERE gameIdentifier = 'D26')
  AND artistId = (SELECT artistId FROM artist WHERE internalTitle = 'Haley');

UPDATE songVersion
SET internalDescription = NULL
WHERE songId = (SELECT songId FROM songGameIdentifier WHERE gameIdentifier = 'D26')
  AND versionId = (SELECT versionId FROM _nx_version WHERE key = 'NX')
  AND internalDescription = 'This song has no actual title. Both Haley and Sam-I-Am are artists.';

WITH titles(code, title) AS (
    VALUES ('304',  'With My Lover'),
           ('D36',  'BanYa-P Classic Remix'),
           ('DB54', '2nd Hidden Remix')
)
INSERT INTO songTitle (songTitleId, songId, languageId, title)
SELECT (SELECT max(songTitleId) FROM songTitle) + row_number() OVER (ORDER BY t.code),
       g.songId, l.languageId, t.title
FROM titles t JOIN songGameIdentifier g ON g.gameIdentifier = t.code
JOIN language l ON l.internalTitle = 'English';

INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT t.songTitleId, t.songId, t.languageId, v.versionId
FROM songTitle t JOIN songGameIdentifier g USING (songId) JOIN language l USING (languageId)
JOIN _nx_version v ON v.key = CASE WHEN g.gameIdentifier = 'DB54' THEN 'Exceed 2' ELSE 'NX' END
WHERE g.gameIdentifier IN ('304', 'D36', 'DB54') AND l.internalTitle = 'English';

WITH bpms(code, bpmMin, bpmMax, versionKey) AS (
    VALUES
        ('304',  124, 124, 'NX'),
        ('820',  140, 202, 'NX'),
        ('C01',  120, 190, 'NX'),
        ('D26',  112, 112, 'NX'),
        ('D36',   92, 180, 'NX'),
        ('DB54', 140, 140, '2nd')
)
INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT b.songBpmId, b.songId, v.versionId
FROM bpms x JOIN songGameIdentifier g ON g.gameIdentifier = x.code
JOIN songBpm b ON b.songId = g.songId AND b.bpmMin = x.bpmMin AND b.bpmMax = x.bpmMax
JOIN _nx_version v ON v.key = x.versionKey;

DROP TABLE _nx_dd01_ids;
DROP TABLE _nx_db54_early_tag;
DROP TABLE _nx_db54_early_event;
DROP TABLE _nx_db54_early_chart;
DROP TABLE _nx_db54;
DROP TABLE _nx_db54_code;
DROP TABLE _nx_early_rating;
DROP TABLE _nx_chart_fix;
DROP TABLE _nx_chart_ids;
DROP TABLE _nx_song_ids;
DROP TABLE _nx_title;
DROP VIEW _nx_chart_tags;
DROP TABLE _nx_unlock;
DROP VIEW _nx_chart_keys;
DROP TABLE _nx_chart_event;
DROP VIEW _nx_observed;
DROP TABLE _nx_slot;
DROP TABLE _nx_snapshot;
DROP TABLE _nx_history;
DROP VIEW _nx_credits;
DROP TABLE _nx_early_code;
DROP TABLE _nx_track;
DROP TABLE _nx_version;
DROP TABLE _nx_chain;
DROP TABLE _nx_release;

COMMIT;
