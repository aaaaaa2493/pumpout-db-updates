-- Iteration 04: backfill Exceed 2 Arcade after 00–03.
-- Pump Haven song lists and mix appearances:
-- https://web.archive.org/web/20200123070009/http://www.ph-online.net/html/ph_songlist1.html
-- https://web.archive.org/web/20200128132832/http://www.ph-online.net/html/ph_songlist2.html
-- https://web.archive.org/web/20200220213312/http://www.ph-online.net/html/ph_mixapplist.html
-- Korean titles: https://m.namu.moe/w/펌프%20잇%20업/수록곡
-- Koul and the Spanish cuts: https://m.namu.moe/w/펌프%20잇%20업%20The%202nd%20Dance%20Floor and https://m.namu.moe/w/펌프%20잇%20업%20EXCEED
-- Spanish audio in Exceed: https://github.com/pumpitupdev/piu-game-docs/blob/main/game/15-exc.md#hidden-songs-unlock
-- Exceed 2 menu: https://youtu.be/qDGxJ5mnr4s
-- Unlocks and Raw bonus: https://github.com/pumpitupdev/piu-game-docs/blob/main/game/16-exc2.md
-- Chart changes: https://cjiwakura.proboards.com/thread/11/pump-exceed-tracklist-game-information
-- Born to Be Alive Nightmare: https://youtu.be/rZU27RTYlvk
-- Extravaganza Hard and Double history: https://m.namu.moe/w/Extravaganza#s-4.1.2
-- PREX 3 Nightmare display: https://m.namu.moe/w/펌프%20잇%20업%20THE%20PREX%203#s-2.5
-- As I Told U Crazy revision: https://youtu.be/YCJsFlYhptA
-- Pierrot PREX 3 revisions: https://youtu.be/tIPsemvHKPU, https://youtu.be/U1dk_IutUyk, https://youtu.be/c2HaCQBx3D0
-- Apply once after 03: sqlite3 -bail DATABASE < FILE

BEGIN IMMEDIATE;

CREATE TEMP TABLE _exc2_release(key TEXT PRIMARY KEY, mixTitle TEXT NOT NULL, versionTitle TEXT NOT NULL);
INSERT INTO _exc2_release VALUES
    ('1st',        'The 1st Dance Floor',          'default'),
    ('2nd',        '2nd Ultimate Remix',           'default'),
    ('3rd',        '3rd O.B.G',                    'default'),
    ('SE',         'The O.B.G / Season Evolution', 'default'),
    ('Collection', 'The Collection',               'default'),
    ('Perfect',    'The Perfect Collection',       'default'),
    ('Extra',      'Extra',                        'default'),
    ('Premiere',   'The Premiere',                 'default'),
    ('PREX',       'The Prex',                     'default'),
    ('Rebirth',    'The Rebirth',                  'default'),
    ('Premiere 2', 'The Premiere 2',               'default'),
    ('PREX 2',     'The Prex 2',                   'default'),
    ('Premiere 3', 'The Premiere 3',               'default'),
    ('PREX 3',     'The Prex 3',                   'default'),
    ('Exceed',     'Exceed',                       'default'),
    ('Exceed 2',   'Exceed 2',                     'default'),
    ('Zero',       'Zero',                         'default');

CREATE TEMP TABLE _exc2_chain AS
WITH RECURSIVE ancestors(versionId, parentVersionId, depth) AS (
    SELECT v.versionId, v.parentVersionId, 0
    FROM version v JOIN mix m USING (mixId)
    WHERE m.internalTitle = 'Zero' AND v.internalTitle = 'default'
    UNION ALL
    SELECT v.versionId, v.parentVersionId, a.depth + 1
    FROM ancestors a JOIN version v ON v.versionId = a.parentVersionId
)
SELECT versionId, -depth AS position FROM ancestors;

CREATE TEMP TABLE _exc2_version(key TEXT PRIMARY KEY, versionId INTEGER NOT NULL, position INTEGER NOT NULL);
INSERT OR ROLLBACK INTO _exc2_version
SELECT r.key, v.versionId, c.position
FROM _exc2_release r
LEFT JOIN mix m ON m.internalTitle = r.mixTitle
LEFT JOIN version v ON v.mixId = m.mixId AND v.internalTitle = r.versionTitle
LEFT JOIN _exc2_chain c USING (versionId);

CREATE TEMP TABLE _exc2_track(
    code TEXT PRIMARY KEY, title TEXT NOT NULL, categoryTitle TEXT NOT NULL,
    bpm REAL NOT NULL, debut TEXT NOT NULL, artists TEXT NOT NULL
);
INSERT INTO _exc2_track VALUES
    ('104', 'Passion',                      'K-POP',       125,   '1st',        '["Yu Seung Jun"]'),
    ('203', 'Koul',                         'ORIGINAL',    102,   '2nd',        '["BanYa"]'),
    ('315', 'To the Top',                   'K-POP',       120,   '3rd',        '["6 Mill. Bionic Juno"]'),
    ('411', 'A-Trap',                       'K-POP',       125.1, 'SE',         '["Baby V.O.X"]'),
    ('508', 'As I Told U',                  'K-POP',       119.5, 'Perfect',    '["Kim Sung Jae"]'),
    ('719', 'Go Away!',                     'K-POP',       103,   'Rebirth',    '["To-Ya"]'),
    ('721', 'Gotta Be Kidding!',            'K-POP',       138.3, 'Rebirth',    '["Hanul"]'),
    ('801', 'Bambole',                      'WORLD MUSIC', 128,   'Premiere 3', '["Papa Gonzales"]'),
    ('810', 'Fiesta Macarena Pt. 1',        'WORLD MUSIC', 130.5, 'Premiere 3', '["DJ Paula"]'),
    ('812', 'On Your Side',                 'WORLD MUSIC', 123,   'Premiere 3', '["Kay Kent"]'),
    ('813', 'Everybody',                    'WORLD MUSIC', 110,   'Premiere 3', '["Carlos T. Quila"]'),
    ('815', 'Lay it Down',                  'WORLD MUSIC', 130.5, 'Premiere 3', '["Fresno"]'),
    ('816', 'Let the Sunshine In',          'WORLD MUSIC', 128,   'Premiere 3', '["Lisa Cool & The South Spirit"]'),
    ('921', 'Pierrot',                      'K-POP',       100,   'Extra',      '["Lee Hyun Do"]'),
    ('A13', 'Flamenco',                     'K-POP',       105,   'Exceed',     '["Oliver"]'),
    ('A16', 'Ba Be Loo Be Ra',              'WORLD MUSIC', 126,   'Exceed',     '["Kristeen"]'),
    ('A24', 'Born to Be Alive',             'WORLD MUSIC', 124.4, 'Exceed',     '["Patrick Hernandez","Belén Thomas"]'),
    ('A25', 'Xibom Bombom',                 'WORLD MUSIC', 148,   'Exceed',     '["Los Del Ritmo"]'),
    ('A26', 'Oh! Rosa (Spanish Version)',   'ORIGINAL',    148,   'Exceed',     '["BanYa"]'),
    ('A27', 'First Love (Spanish Version)', 'ORIGINAL',    104,   'Exceed',     '["BanYa"]');

CREATE TEMP VIEW _exc2_card_path AS
-- 104.png belongs to Native; 203.png belongs to NoNoNo.
SELECT code, '/img/card/' ||
       CASE code WHEN '104' THEN 'Exceed2_Passion' WHEN '203' THEN 'Exceed2_Koul' ELSE code END || '.png' AS path
FROM _exc2_track
UNION ALL
SELECT '913', '/img/card/913.png';

CREATE TEMP VIEW _exc2_credits AS
SELECT t.code, j.value AS title, j.key AS creditOrder, CASE WHEN j.key = 0 THEN '' ELSE '&' END AS prefix
FROM _exc2_track t, json_each(t.artists) j;

CREATE TEMP TABLE _exc2_history(
    code TEXT NOT NULL, versionKey TEXT NOT NULL, operationTitle TEXT NOT NULL,
    description TEXT, PRIMARY KEY (code, versionKey)
);
INSERT INTO _exc2_history
SELECT code, debut, 'INSERT', NULL FROM _exc2_track;

INSERT INTO _exc2_history VALUES
    ('104', '2nd',        'DELETE', NULL),
    ('104', 'Collection', 'REVIVE', NULL),
    ('104', 'Rebirth',    'DELETE', NULL),
    ('104', 'Premiere 2', 'REVIVE', NULL),
    ('104', 'Premiere 3', 'DELETE', NULL),
    ('104', 'PREX 3',     'REVIVE', NULL),
    ('203', '3rd',        'DELETE', NULL),
    ('203', 'Collection', 'REVIVE', NULL),
    ('203', 'Rebirth',    'DELETE', NULL),
    ('203', 'Premiere 2', 'REVIVE', NULL),
    ('203', 'Premiere 3', 'DELETE', NULL),
    ('203', 'PREX 3',     'REVIVE', NULL),
    ('315', 'Rebirth',    'DELETE', NULL),
    ('315', 'PREX 2',     'REVIVE', NULL),
    ('315', 'Premiere 3', 'DELETE', NULL),
    ('315', 'Exceed 2',   'REVIVE', NULL),
    ('411', 'Extra',      'DELETE', NULL),
    ('411', 'Premiere',   'REVIVE', NULL),
    ('411', 'Rebirth',    'DELETE', NULL),
    ('411', 'Premiere 2', 'REVIVE', NULL),
    ('411', 'PREX 2',     'DELETE', NULL),
    ('411', 'Exceed 2',   'REVIVE', NULL),
    ('508', 'Extra',      'DELETE', NULL),
    ('508', 'Premiere',   'REVIVE', NULL),
    ('508', 'Rebirth',    'DELETE', NULL),
    ('508', 'Premiere 2', 'REVIVE', NULL),
    ('508', 'PREX 2',     'DELETE', NULL),
    ('508', 'Premiere 3', 'REVIVE', NULL),
    ('921', 'Premiere',   'DELETE', NULL),
    ('921', 'PREX',       'REVIVE', NULL),
    ('921', 'Rebirth',    'DELETE', NULL),
    ('921', 'PREX 2',     'REVIVE', NULL),
    ('A26', 'Exceed 2',   'EXISTS', NULL),
    ('A27', 'Exceed 2',   'EXISTS', NULL);

CREATE TEMP TABLE _exc2_unlock(
    code TEXT PRIMARY KEY, fromKey TEXT NOT NULL, untilKey TEXT NOT NULL, description TEXT NOT NULL
);
INSERT INTO _exc2_unlock VALUES
    ('203', '2nd',    '3rd',      'Unlock condition: Earn 100 S ranks on Hate.'),
    ('205', '2nd',    '3rd',      'Unlock condition: Earn 100 S ranks on Koul, or earn an S on Final Audition in Stage 3 to play Extravaganza in Stage 4.'),
    ('A26', 'Exceed', 'Exceed 2', 'Unlock condition: Enter 991739799.'),
    ('A27', 'Exceed', 'Exceed 2', 'Unlock condition: Enter 991739799.');

UPDATE _exc2_history
SET description = (SELECT u.description FROM _exc2_unlock u WHERE u.code = _exc2_history.code)
WHERE (code, versionKey) IN (SELECT code, fromKey FROM _exc2_unlock);

INSERT INTO _exc2_history
SELECT code, 'Zero', 'DELETE', NULL FROM _exc2_track;

CREATE TEMP TABLE _exc2_snapshot(
    code TEXT NOT NULL, versionKey TEXT NOT NULL,
    normal TEXT, hard TEXT, crazy TEXT, freestyle TEXT, nightmare TEXT,
    oldDouble TEXT, halfDouble TEXT,
    PRIMARY KEY (code, versionKey)
);
INSERT INTO _exc2_snapshot (code, versionKey, normal, hard, crazy, oldDouble, halfDouble) VALUES
    ('104', '1st',         2,    5, NULL,    5, NULL),
    ('203', '2nd',      NULL,    5, NULL,    5, NULL),
    ('315', '3rd',         3,    5, NULL, NULL, NULL),
    ('411', 'SE',          4,    5,    5,    5, NULL),
    ('508', 'Perfect',     3,    5,    2,    5, NULL),
    ('719', 'Rebirth',     3,    5,    4,    5,    4),
    ('721', 'Rebirth',     3,    4,    6,    3,    4),
    ('719', 'PREX 2',      3,    5,    4,    5, NULL),
    ('721', 'PREX 2',      3,    4,    6,    3, NULL),
    ('719', 'Premiere 3',  3,    5,    4,    5,    4),
    ('721', 'Premiere 3',  3,    4,    6,    3,    4),
    ('801', 'Premiere 3',  3,    6,    8,    6,    5),
    ('810', 'Premiere 3',  2,    5,    5,    5,    5),
    ('812', 'Premiere 3',  2,    4,    1,    4,    4),
    ('813', 'Premiere 3',  2,    1,    3,    4,    5),
    ('815', 'Premiere 3',  4,    5,    5,    5,    4),
    ('816', 'Premiere 3',  3,    4,    4,    3,    3),
    ('921', 'Extra',       1,    5, NULL,    5, NULL);

-- PREX 3 displayed skulls for Nightmare, not the later numeric ratings.
INSERT INTO _exc2_snapshot (code, versionKey, normal, hard, crazy, freestyle, nightmare, halfDouble) VALUES
    ('104', 'PREX 3',     2,    5, NULL,    5, NULL, NULL),
    ('203', 'PREX 3',  NULL,    5,    7,    5, NULL, NULL),
    ('508', 'PREX 3',     3,    5,    2,    5, '??', NULL),
    ('719', 'PREX 3',     3,    5,    4,    5, NULL,    4),
    ('721', 'PREX 3',     3,    4,    6,    3, NULL,    4),
    ('801', 'PREX 3',     3,    6,    8,    6, '??',    5),
    ('810', 'PREX 3',     2,    5,    5,    5, NULL,    5),
    ('812', 'PREX 3',     2,    4,    1,    4, NULL,    4),
    ('813', 'PREX 3',     2,    1,    3,    4, NULL,    5),
    ('815', 'PREX 3',     4,    5,    6,    4, NULL,    4),
    ('816', 'PREX 3',     3,    4,    4,    3, NULL,    3),
    ('921', 'PREX 3',     1,    5,    8,    5, '??', NULL);

INSERT INTO _exc2_snapshot (code, versionKey, normal, hard, crazy, freestyle, nightmare) VALUES
    ('104', 'Exceed',     2,    5, NULL,    4, NULL),
    ('203', 'Exceed',  NULL,    5,    8,    4, NULL),
    ('508', 'Exceed',     2,    5,   10,    4,   10),
    ('719', 'Exceed',     1,    4,    9,    5, NULL),
    ('721', 'Exceed',     1,    4,   11,    3, NULL),
    ('801', 'Exceed',     1,    7,   12,    6,   13),
    ('810', 'Exceed',     2,    4,    7,    6, NULL),
    ('812', 'Exceed',     1,    4,    8,    5, NULL),
    ('813', 'Exceed',     1,    6,    8,    5, NULL),
    ('815', 'Exceed',     3,    5,    8,    5, NULL),
    ('816', 'Exceed',     2,    4,    8,    3, NULL),
    ('921', 'Exceed',     2,    5,   11,    5,   12),
    ('A13', 'Exceed',     3,    5,    9,    5,   11),
    ('A16', 'Exceed',     1,    4,    9,    5,   12),
    ('A24', 'Exceed',     2,    5,   11,    4,   12),
    ('A25', 'Exceed',     3,    4,    8,    4,   10),
    ('A26', 'Exceed',     3,    5,    9,    6, NULL),
    ('A27', 'Exceed',     1,    4,    9,    3, NULL);

INSERT INTO _exc2_snapshot (code, versionKey, normal, hard, crazy, freestyle, nightmare) VALUES
    ('104', 'Exceed 2',   1,    5, NULL,    5, NULL),
    ('203', 'Exceed 2',NULL,    5,   10,    5, NULL),
    ('315', 'Exceed 2',   1,    5, NULL, NULL, NULL),
    ('411', 'Exceed 2',   1,    5,   12,    4,   14),
    ('508', 'Exceed 2',   2,    5,    9,    5,   12),
    ('719', 'Exceed 2',   2,    4,    9,    6, NULL),
    ('721', 'Exceed 2',   1,    4,   13,    3, NULL),
    ('801', 'Exceed 2',   2,    9,   11,    6,   12),
    ('810', 'Exceed 2',   2,    5,    8,    6, NULL),
    ('812', 'Exceed 2',   1,    4,    7,    5, NULL),
    ('813', 'Exceed 2',   1,    6,    8,    6, NULL),
    ('815', 'Exceed 2',   3,    5,    8,    5, NULL),
    ('816', 'Exceed 2',   2,    4,    7,    4, NULL),
    ('921', 'Exceed 2',   2,    5,   12,    5,   12),
    ('A13', 'Exceed 2',   2,    5,    9,    5,   11),
    ('A16', 'Exceed 2',   1,    4,    9,    5,   13),
    ('A24', 'Exceed 2',   2,    5,    9,    5,   12),
    ('A25', 'Exceed 2',   1,    5,    8,    5,    9),
    ('A26', 'Exceed 2',   3,    6,    9,    7, NULL),
    ('A27', 'Exceed 2',   1,    4,    9,    4, NULL);

CREATE TEMP TABLE _exc2_slot(key TEXT PRIMARY KEY, labelTitle TEXT, modeTitle TEXT NOT NULL);
INSERT INTO _exc2_slot VALUES
    ('N',   'NORMAL',      'Single'),
    ('H',   'HARD',        'Single'),
    ('H2',  'HARD',        'Single'),
    ('N2',  'NORMAL',      'Single'),
    ('C',   'CRAZY',       'Single'),
    ('C2',  'CRAZY',       'Single'),
    ('FS',  'FREESTYLE',   'Double'),
    ('NM',  'NIGHTMARE',   'Double'),
    ('NM2', 'NIGHTMARE',   'Double'),
    ('NMP', 'NIGHTMARE',   'Double'),
    ('D',   NULL,          'Double'),
    ('HD',  'HALF-DOUBLE', 'Half-Double');

CREATE TEMP VIEW _exc2_observed AS
SELECT x.code, x.versionKey,
       CASE WHEN x.code = '411' AND x.key = 'C' AND x.versionKey = 'Exceed 2' THEN 'C2'
            WHEN x.code = '508' AND x.key = 'C' AND x.versionKey IN ('PREX 3', 'Exceed', 'Exceed 2') THEN 'C2'
            WHEN x.code = '921' AND x.key = 'N' AND x.versionKey IN ('PREX 3', 'Exceed', 'Exceed 2') THEN 'N2'
            WHEN x.code = '921' AND x.key = 'H' AND x.versionKey IN ('PREX 3', 'Exceed', 'Exceed 2') THEN 'H2'
            WHEN x.code = '104' AND x.key = 'FS' THEN 'D'
            WHEN x.code = 'A24' AND x.key = 'NM' AND x.versionKey = 'Exceed 2' THEN 'NM2'
            WHEN x.key = 'NM' AND x.versionKey = 'PREX 3' THEN 'NMP'
            ELSE x.key END AS slot,
       CASE WHEN x.level = '??' THEN '??' ELSE printf('%02d', CAST(x.level AS INTEGER)) END AS difficultyTitle
FROM (
    SELECT *, CASE key
        WHEN 'N' THEN normal WHEN 'H' THEN hard WHEN 'C' THEN crazy
        WHEN 'FS' THEN freestyle WHEN 'NM' THEN nightmare
        WHEN 'D' THEN oldDouble WHEN 'HD' THEN halfDouble
    END AS level
    FROM _exc2_snapshot CROSS JOIN _exc2_slot
) x
WHERE x.level IS NOT NULL;

CREATE TEMP TABLE _exc2_chart_event AS
WITH states AS (
    SELECT t.code, p.versionId, p.position,
           (SELECT h.operationTitle FROM _exc2_history h JOIN _exc2_version v ON v.key = h.versionKey
            WHERE h.code = t.code AND v.position <= p.position ORDER BY v.position DESC LIMIT 1) AS operationTitle,
           (SELECT s.versionKey FROM _exc2_snapshot s JOIN _exc2_version v ON v.key = s.versionKey
            WHERE s.code = t.code AND v.position <= p.position ORDER BY v.position DESC LIMIT 1) AS snapshot
    FROM _exc2_track t CROSS JOIN _exc2_chain p
), ratings AS (
    SELECT s.code, s.versionId, s.position, k.key AS slot, o.difficultyTitle
    FROM states s CROSS JOIN _exc2_slot k
    LEFT JOIN _exc2_observed o ON o.code = s.code AND o.versionKey = s.snapshot AND o.slot = k.key
                             AND s.operationTitle IN ('INSERT', 'REVIVE', 'EXISTS')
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

-- The original 2nd Hard and Double are not the O.B.G. patterns restored in Zero.
WITH events(slot, versionKey, operationTitle, difficultyTitle) AS (
    VALUES
        ('H', '2nd',        'INSERT', '08'),
        ('H', '3rd',        'DELETE', NULL),
        ('H', 'Collection', 'REVIVE', NULL),
        ('H', 'Rebirth',    'DELETE', NULL),
        ('H', 'Premiere 2', 'REVIVE', NULL),
        ('H', 'Exceed',     NULL,     '06'),
        ('H', 'Exceed 2',   NULL,     '07'),
        ('H', 'Zero',       'DELETE', NULL),
        ('D', '2nd',        'INSERT', '07'),
        ('D', '3rd',        'DELETE', NULL),
        ('D', 'Collection', 'REVIVE', NULL),
        ('D', 'Rebirth',    'DELETE', NULL),
        ('D', 'Premiere 2', 'REVIVE', NULL),
        ('D', 'Exceed',     NULL,     '06'),
        ('D', 'Exceed 2',   NULL,     '07'),
        ('D', 'Zero',       'DELETE', NULL)
)
INSERT INTO _exc2_chart_event (code, slot, versionId, operationTitle, difficultyTitle)
SELECT '205', e.slot, v.versionId, e.operationTitle, e.difficultyTitle
FROM events e JOIN _exc2_version v ON v.key = e.versionKey;

CREATE TEMP VIEW _exc2_chart_keys AS
SELECT e.code, e.slot, e.versionId, k.labelTitle, k.modeTitle
FROM _exc2_chart_event e JOIN _exc2_slot k ON k.key = e.slot WHERE e.operationTitle = 'INSERT';

CREATE TEMP VIEW _exc2_chart_tags AS
SELECT k.code, k.slot, k.versionId,
       CASE WHEN k.slot = 'N' AND v.position < p.position THEN 'EASY' ELSE k.labelTitle END AS labelTitle,
       'INSERT' AS operationTitle
FROM _exc2_chart_keys k JOIN _exc2_chain v USING (versionId)
JOIN _exc2_version p ON p.key = 'Collection'
WHERE k.labelTitle IS NOT NULL
UNION ALL
SELECT k.code, k.slot, p.versionId, 'EASY', 'DELETE'
FROM _exc2_chart_keys k JOIN _exc2_chain v USING (versionId)
JOIN _exc2_version p ON p.key = 'Collection' AND v.position < p.position
WHERE k.slot = 'N'
UNION ALL
SELECT k.code, k.slot, p.versionId, 'NORMAL', 'INSERT'
FROM _exc2_chart_keys k JOIN _exc2_chain v USING (versionId)
JOIN _exc2_version p ON p.key = 'Collection' AND v.position < p.position
WHERE k.slot = 'N'
UNION ALL
SELECT k.code, k.slot, v.versionId, 'FREESTYLE', 'INSERT'
FROM _exc2_chart_keys k JOIN _exc2_version v ON v.key = 'PREX 3'
WHERE k.code IN ('104', '205') AND k.slot = 'D'
UNION ALL
SELECT k.code, k.slot, v.versionId, 'UNLOCK REQUIRED',
       CASE v.key WHEN u.fromKey THEN 'INSERT' ELSE 'DELETE' END
FROM _exc2_unlock u JOIN _exc2_version f ON f.key = u.fromKey
JOIN _exc2_chart_keys k ON k.code = u.code AND k.versionId = f.versionId
JOIN _exc2_version v ON v.key IN (u.fromKey, u.untilKey);

CREATE TEMP TABLE _exc2_title(
    code TEXT NOT NULL, languageTitle TEXT NOT NULL, title TEXT NOT NULL, PRIMARY KEY (code, languageTitle)
);
INSERT INTO _exc2_title SELECT code, 'English', title FROM _exc2_track;
INSERT INTO _exc2_title VALUES
    ('104', 'Korean', '열정'),
    ('203', 'Korean', '코울'),
    ('315', 'Korean', '투 더 탑'),
    ('411', 'Korean', '올가미'),
    ('508', 'Korean', '말하자면'),
    ('719', 'Korean', '가'),
    ('721', 'Korean', '웃기네'),
    ('801', 'Korean', '밤볼레'),
    ('810', 'Korean', '피에스타 마카레나 파트 1'),
    ('812', 'Korean', '온 유어 사이드'),
    ('813', 'Korean', '에브리바디'),
    ('815', 'Korean', '레이 잇 다운'),
    ('816', 'Korean', '렛 더 선샤인'),
    ('921', 'Korean', '삐에로'),
    ('A13', 'Korean', '플라멩코'),
    ('A16', 'Korean', '바 비 루 비 라'),
    ('A24', 'Korean', '본 투 비 얼라이브'),
    ('A25', 'Korean', '엑시봄 봄봄'),
    ('A26', 'Korean', '오! 로사 (스페인어)'),
    ('A27', 'Korean', '첫사랑 (스페인어)');

CREATE TEMP TABLE _exc2_song_ids AS
SELECT t.*, c.cutId, cat.categoryId, v.versionId AS debutVersionId,
       (SELECT max(songId) FROM song) + row_number() OVER (ORDER BY t.code) AS songId
FROM _exc2_track t
LEFT JOIN cut c ON c.internalTitle = 'Arcade'
LEFT JOIN category cat ON cat.internalTitle = t.categoryTitle
LEFT JOIN _exc2_version v ON v.key = t.debut;

INSERT INTO artist (artistId, internalTitle)
SELECT (SELECT max(artistId) FROM artist) + row_number() OVER (ORDER BY x.title), x.title
FROM (SELECT DISTINCT title FROM _exc2_credits) x
WHERE NOT EXISTS (SELECT 1 FROM artist WHERE lower(internalTitle) = lower(x.title));

INSERT INTO song (songId, cutId, internalTitle)
SELECT songId, cutId, title FROM _exc2_song_ids;

INSERT INTO songArtist (songId, artistId, sortOrder, prefix)
SELECT t.songId, a.artistId, c.creditOrder, c.prefix
FROM _exc2_song_ids t JOIN _exc2_credits c USING (code)
LEFT JOIN artist a ON lower(a.internalTitle) = lower(c.title);

INSERT INTO songGameIdentifier (songGameIdentifierId, songId, gameIdentifier)
SELECT (SELECT max(songGameIdentifierId) FROM songGameIdentifier)
       + row_number() OVER (ORDER BY code), songId, code
FROM _exc2_song_ids;

INSERT INTO songGameIdentifierVersion (songGameIdentifierId, versionId, operationId, internalDescription)
SELECT g.songGameIdentifierId, t.debutVersionId, o.operationId, NULL
FROM _exc2_song_ids t JOIN songGameIdentifier g ON g.songId = t.songId AND g.gameIdentifier = t.code
JOIN operation o ON o.internalTitle = 'INSERT';

INSERT INTO songCategory (songCategoryId, songId, categoryId)
SELECT (SELECT max(songCategoryId) FROM songCategory)
       + row_number() OVER (ORDER BY code), songId, categoryId
FROM _exc2_song_ids;

INSERT INTO songCategoryVersion (songCategoryId, songId, versionId)
SELECT c.songCategoryId, t.songId, t.debutVersionId
FROM _exc2_song_ids t JOIN songCategory c USING (songId);

INSERT INTO songBpm (songBpmId, songId, bpmMin, bpmMax)
SELECT (SELECT max(songBpmId) FROM songBpm)
       + row_number() OVER (ORDER BY code), songId, bpm, bpm
FROM _exc2_song_ids;

INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT b.songBpmId, t.songId, t.debutVersionId
FROM _exc2_song_ids t JOIN songBpm b USING (songId);

INSERT INTO songTitle (songTitleId, songId, languageId, title)
SELECT (SELECT max(songTitleId) FROM songTitle)
       + row_number() OVER (ORDER BY t.code, st.languageTitle), t.songId, l.languageId, st.title
FROM _exc2_song_ids t JOIN _exc2_title st USING (code)
LEFT JOIN language l ON l.internalTitle = st.languageTitle;

INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT st.songTitleId, t.songId, st.languageId, t.debutVersionId
FROM _exc2_song_ids t JOIN songTitle st USING (songId);

INSERT INTO songCard (songCardId, songId, path, sortOrder)
SELECT (SELECT max(songCardId) FROM songCard)
       + row_number() OVER (ORDER BY t.code), t.songId, p.path, 0
FROM _exc2_song_ids t JOIN _exc2_card_path p USING (code);

INSERT INTO songCardVersion (songCardId, versionId, operationId, internalDescription)
SELECT c.songCardId, t.debutVersionId, o.operationId, NULL
FROM _exc2_song_ids t JOIN songCard c USING (songId)
JOIN operation o ON o.internalTitle = 'INSERT';

INSERT INTO songVersion (songId, versionId, operationId, internalDescription)
SELECT t.songId, v.versionId, o.operationId, h.description
FROM _exc2_song_ids t JOIN _exc2_history h USING (code)
LEFT JOIN _exc2_version v ON v.key = h.versionKey
LEFT JOIN operation o ON o.internalTitle = h.operationTitle;

CREATE TEMP TABLE _exc2_chart_ids AS
SELECT k.code, k.slot, k.modeTitle, g.songId,
       (SELECT max(chartId) FROM chart) + row_number() OVER (ORDER BY k.code, k.slot) AS chartId
FROM _exc2_chart_keys k LEFT JOIN songGameIdentifier g ON g.gameIdentifier = k.code;

INSERT INTO chart (chartId, songId)
SELECT chartId, songId FROM _exc2_chart_ids;

WITH credits(code, stepmakerTitle, slots) AS (
    VALUES
        -- Explicit ANDAMIRO credits from the source descriptions.
        -- https://youtu.be/IUrcHHta_DM, https://youtu.be/RafFU4RXDYI, https://youtu.be/tCp-uzrdyig
        ('104', 'ANDAMIRO', '["N","H","D"]'),
        -- https://youtu.be/A2yPT7oSn5s, https://youtu.be/CrbwUwC4EsA
        ('A13', 'ANDAMIRO', '["C","NM"]'),
        -- https://youtu.be/IeGYc66qCMs and https://youtu.be/rZU27RTYlvk
        ('A24', 'ANDAMIRO', '["C","NM","NM2"]'),
        -- Use ANDAMIRO as the fallback where no source credits the chart.
        ('205', 'ANDAMIRO', '["H","D"]'),
        ('203', 'ANDAMIRO', '["H","C","FS","D"]'),
        ('315', 'ANDAMIRO', '["N","H"]'),
        ('411', 'ANDAMIRO', '["N","H","C","C2","FS","NM","D"]'),
        ('508', 'ANDAMIRO', '["N","H","C","C2","FS","NM","NMP","D"]'),
        ('719', 'ANDAMIRO', '["N","H","C","FS","D","HD"]'),
        ('721', 'ANDAMIRO', '["N","H","C","FS","D","HD"]'),
        ('801', 'ANDAMIRO', '["N","H","C","FS","NM","NMP","D","HD"]'),
        ('810', 'ANDAMIRO', '["N","H","C","FS","D","HD"]'),
        ('812', 'ANDAMIRO', '["N","H","C","FS","D","HD"]'),
        ('813', 'ANDAMIRO', '["N","H","C","FS","D","HD"]'),
        ('815', 'ANDAMIRO', '["N","H","C","FS","D","HD"]'),
        ('816', 'ANDAMIRO', '["N","H","C","FS","D","HD"]'),
        ('921', 'ANDAMIRO', '["N","H","N2","H2","C","FS","NM","NMP","D"]'),
        ('A13', 'ANDAMIRO', '["N","H","FS"]'),
        ('A16', 'ANDAMIRO', '["N","H","C","FS","NM"]'),
        ('A24', 'ANDAMIRO', '["N","H","FS"]'),
        ('A25', 'ANDAMIRO', '["N","H","C","FS","NM"]'),
        ('A26', 'ANDAMIRO', '["N","H","C","FS"]'),
        ('A27', 'ANDAMIRO', '["N","H","C","FS"]')
)
INSERT OR ROLLBACK INTO chartStepmaker (chartId, stepmakerId, sortOrder, prefix)
SELECT c.chartId, s.stepmakerId, 0, ''
FROM credits x CROSS JOIN json_each(x.slots) j
LEFT JOIN _exc2_chart_ids c ON c.code = x.code AND c.slot = j.value
LEFT JOIN stepmaker s ON s.internalTitle = x.stepmakerTitle;

-- A26 and A27 use the respective 401 and 402 patterns with distinct Spanish audio.
INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, e.versionId, o.operationId, u.description
FROM _exc2_chart_ids c JOIN _exc2_chart_event e USING (code, slot)
JOIN operation o ON o.internalTitle = e.operationTitle
JOIN _exc2_version v USING (versionId)
LEFT JOIN _exc2_unlock u ON u.code = e.code AND u.fromKey = v.key
WHERE e.operationTitle IS NOT NULL;

-- The Spanish charts remain playable without the Exceed code.
INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, v.versionId, o.operationId, NULL
FROM _exc2_chart_ids c JOIN _exc2_unlock u USING (code)
JOIN _exc2_version v ON v.key = u.untilKey
JOIN operation o ON o.internalTitle = 'EXISTS'
WHERE c.code IN ('A26', 'A27');

INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating)
       + row_number() OVER (ORDER BY x.chartId, x.difficultyTitle), x.chartId, m.modeId, d.difficultyId
FROM (
    SELECT DISTINCT c.chartId, c.modeTitle, e.difficultyTitle
    FROM _exc2_chart_ids c JOIN _exc2_chart_event e USING (code, slot)
    WHERE e.difficultyTitle IS NOT NULL
) x
LEFT JOIN mode m ON m.internalTitle = x.modeTitle
LEFT JOIN difficulty d ON d.internalTitle = x.difficultyTitle;

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT r.chartRatingId, c.chartId, e.versionId
FROM _exc2_chart_ids c JOIN _exc2_chart_event e USING (code, slot)
JOIN mode m ON m.internalTitle = c.modeTitle
JOIN difficulty d ON d.internalTitle = e.difficultyTitle
JOIN chartRating r ON r.chartId = c.chartId AND r.modeId = m.modeId AND r.difficultyId = d.difficultyId;

INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT max(chartLabelId) FROM chartLabel)
       + row_number() OVER (ORDER BY x.chartId, x.labelTitle), x.chartId, l.labelId
FROM (
    SELECT DISTINCT c.chartId, t.labelTitle
    FROM _exc2_chart_ids c JOIN _exc2_chart_tags t USING (code, slot)
) x
LEFT JOIN label l ON l.internalTitle = x.labelTitle;

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT cl.chartLabelId, t.versionId, o.operationId, NULL
FROM _exc2_chart_ids c JOIN _exc2_chart_tags t USING (code, slot)
JOIN label l ON l.internalTitle = t.labelTitle
JOIN chartLabel cl ON cl.labelId = l.labelId AND cl.chartId = c.chartId
JOIN operation o ON o.internalTitle = t.operationTitle;

-- Restore the O.B.G. Hard in Zero, after the 2nd Hard returns in The Collection.
-- Both Doubles are documented in Perfect Collection, but only the 2nd pattern
-- continues into Extra and later releases before Zero.
CREATE TEMP TABLE _exc2_obg_chart (
    slot TEXT PRIMARY KEY, chartId INTEGER NOT NULL UNIQUE
);
WITH slots(slot, labelTitle, modeTitle, zeroLevel) AS (
    VALUES
        ('H', 'HARD',      'Single', '08'),
        ('D', 'FREESTYLE', 'Double', '09')
), matches AS (
    SELECT s.slot, c.chartId
    FROM slots s JOIN songGameIdentifier g ON g.gameIdentifier = '205'
    JOIN chart c USING (songId)
    JOIN chartRatingVersion rv USING (chartId) JOIN chartRating r USING (chartId, chartRatingId)
    JOIN mode m ON m.modeId = r.modeId AND m.internalTitle = s.modeTitle
    JOIN difficulty d ON d.difficultyId = r.difficultyId AND d.internalTitle = s.zeroLevel
    JOIN _exc2_version z ON z.key = 'Zero' AND z.versionId = rv.versionId
    WHERE EXISTS (
        SELECT 1 FROM chartLabel cl JOIN label l USING (labelId)
        WHERE cl.chartId = c.chartId AND l.internalTitle = s.labelTitle
    )
)
INSERT OR ROLLBACK INTO _exc2_obg_chart
SELECT s.slot, m.chartId FROM slots s LEFT JOIN matches m USING (slot);

WITH events(slot, versionKey, operationTitle) AS (
    VALUES
        ('H', 'Zero',    'REVIVE'),
        ('D', 'Perfect', 'REVIVE'),
        ('D', 'Extra',   'DELETE')
)
INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, v.versionId, o.operationId, NULL
FROM events e JOIN _exc2_obg_chart c USING (slot)
JOIN _exc2_version v ON v.key = e.versionKey
JOIN operation o ON o.internalTitle = e.operationTitle;

DELETE FROM chartVersion
WHERE chartId = (SELECT chartId FROM _exc2_obg_chart WHERE slot = 'H')
  AND versionId IN (SELECT versionId FROM _exc2_version WHERE key IN ('Collection', 'Premiere 2'))
  AND operationId = (SELECT operationId FROM operation WHERE internalTitle = 'REVIVE');

DELETE FROM chartRatingVersion
WHERE chartId = (SELECT chartId FROM _exc2_obg_chart WHERE slot = 'H')
  AND versionId IN (SELECT versionId FROM _exc2_version WHERE key IN ('2nd', 'Exceed', 'Exceed 2'));

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT r.chartRatingId, c.chartId, v.versionId
FROM _exc2_obg_chart c JOIN chartRating r USING (chartId)
JOIN mode m ON m.modeId = r.modeId AND m.internalTitle = 'Single'
JOIN difficulty d ON d.difficultyId = r.difficultyId AND d.internalTitle = '07'
JOIN _exc2_version v ON v.key = '3rd'
WHERE c.slot = 'H';

UPDATE chartLabelVersion
SET versionId = (SELECT versionId FROM _exc2_version WHERE key = '3rd')
WHERE versionId = (SELECT versionId FROM _exc2_version WHERE key = '2nd')
  AND chartLabelId IN (
      SELECT cl.chartLabelId FROM _exc2_obg_chart c JOIN chartLabel cl USING (chartId)
      JOIN label l ON l.labelId = cl.labelId AND l.internalTitle = 'HARD' WHERE c.slot = 'H'
  );

-- Extravaganza did not have a Crazy chart until O.B.G.
CREATE TEMP TABLE _exc2_early_crazy(chartId INTEGER NOT NULL PRIMARY KEY);
INSERT INTO _exc2_early_crazy
SELECT DISTINCT c.chartId
FROM songGameIdentifier g JOIN chart c USING (songId)
JOIN chartVersion cv USING (chartId)
JOIN _exc2_version v ON v.key = '2nd' AND v.versionId = cv.versionId
JOIN operation o ON o.operationId = cv.operationId AND o.internalTitle = 'INSERT'
JOIN chartLabel cl USING (chartId) JOIN label l ON l.labelId = cl.labelId AND l.internalTitle = 'CRAZY'
WHERE g.gameIdentifier = '205';

UPDATE chartVersion
SET versionId = (SELECT versionId FROM _exc2_version WHERE key = '3rd')
WHERE versionId = (SELECT versionId FROM _exc2_version WHERE key = '2nd')
  AND chartId IN (SELECT chartId FROM _exc2_early_crazy);

UPDATE chartRatingVersion
SET versionId = (SELECT versionId FROM _exc2_version WHERE key = '3rd')
WHERE versionId = (SELECT versionId FROM _exc2_version WHERE key = '2nd')
  AND chartId IN (SELECT chartId FROM _exc2_early_crazy);

UPDATE chartLabelVersion
SET versionId = (SELECT versionId FROM _exc2_version WHERE key = '3rd')
WHERE versionId = (SELECT versionId FROM _exc2_version WHERE key = '2nd')
  AND chartLabelId IN (
      SELECT cl.chartLabelId FROM _exc2_early_crazy c JOIN chartLabel cl USING (chartId)
  );

-- Nightmare already has the historical Double chart. Add the missing mode name
-- and end it before the later Double Performance version.
WITH freestyle AS (
    SELECT DISTINCT c.chartId
    FROM songGameIdentifier g JOIN chart c USING (songId)
    JOIN chartRatingVersion rv USING (chartId) JOIN chartRating r USING (chartId, chartRatingId)
    JOIN mode m ON m.modeId = r.modeId AND m.internalTitle = 'Double'
    JOIN difficulty d ON d.difficultyId = r.difficultyId AND d.internalTitle = '05'
    JOIN _exc2_version v ON v.key = 'Exceed 2' AND v.versionId = rv.versionId
    WHERE g.gameIdentifier = '306'
)
INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT max(chartLabelId) FROM chartLabel) + row_number() OVER (ORDER BY f.chartId),
       f.chartId, l.labelId
FROM freestyle f JOIN label l ON l.internalTitle = 'FREESTYLE';

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT cl.chartLabelId, v.versionId, o.operationId, NULL
FROM songGameIdentifier g JOIN chart c USING (songId) JOIN chartLabel cl USING (chartId)
JOIN label l ON l.labelId = cl.labelId AND l.internalTitle = 'FREESTYLE'
JOIN _exc2_version v ON v.key IN ('PREX 3', 'Zero')
JOIN operation o ON o.internalTitle = CASE v.key WHEN 'PREX 3' THEN 'INSERT' ELSE 'DELETE' END
WHERE g.gameIdentifier = '306';

-- Radetzky Can Can is already present. Restore its archival titles and metadata.
WITH titles(languageTitle, title) AS (
    VALUES
        ('English', 'Radetzky Can Can'),
        ('Korean',  '라젠스키 캉캉')
)
INSERT INTO songTitle (songTitleId, songId, languageId, title)
SELECT (SELECT max(songTitleId) FROM songTitle) + row_number() OVER (ORDER BY t.languageTitle),
       g.songId, l.languageId, t.title
FROM titles t JOIN language l ON l.internalTitle = t.languageTitle
JOIN songGameIdentifier g ON g.gameIdentifier = '913';

INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT t.songTitleId, t.songId, t.languageId, v.versionId
FROM songGameIdentifier g JOIN songTitle t USING (songId)
JOIN _exc2_version v ON v.key = 'Exceed 2'
WHERE g.gameIdentifier = '913';

-- Korean catalog titles for songs already present in Exceed 2.
-- https://m.namu.moe/w/펌프%20잇%20업/수록곡
-- https://m.namu.moe/w/펌프%20잇%20업/리믹스%20수록%20목록
-- Dignity's full cut: https://m.namu.moe/w/Dignity(CRASH)#s-2.2
CREATE TEMP TABLE _exc2_existing_korean(code TEXT PRIMARY KEY, title TEXT NOT NULL);
INSERT INTO _exc2_existing_korean VALUES
    ('111', '증오'),
    ('318', '우리는'),
    ('413', '뛰어봐'),
    ('821', '태양의 나라'),
    ('906', '스타리안'),
    ('A08', '디그니티'),
    ('A11', '니가 진짜로 원하는게 뭐야'),
    ('A12', '가'),
    ('B02', '핫뜨거'),
    ('B08', '사자후'),
    ('B26', '노바래쉬 리믹스'),
    ('B51', '디그니티 풀 송'),
    ('B54', '클론&잭스키스 리믹스');

INSERT INTO songTitle (songTitleId, songId, languageId, title)
SELECT (SELECT max(songTitleId) FROM songTitle) + row_number() OVER (ORDER BY k.code),
       g.songId, l.languageId, k.title
FROM _exc2_existing_korean k JOIN songGameIdentifier g ON g.gameIdentifier = k.code
JOIN language l ON l.internalTitle = 'Korean'
WHERE NOT EXISTS (
    SELECT 1 FROM songTitle t WHERE t.songId = g.songId AND t.languageId = l.languageId AND t.title = k.title
);

INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT t.songTitleId, t.songId, t.languageId, v.versionId
FROM _exc2_existing_korean k JOIN songGameIdentifier g ON g.gameIdentifier = k.code
JOIN songTitle t ON t.songId = g.songId AND t.title = k.title
JOIN language l ON l.languageId = t.languageId AND l.internalTitle = 'Korean'
JOIN _exc2_version v ON v.key = 'Exceed 2';

INSERT INTO songCard (songCardId, songId, path, sortOrder)
SELECT (SELECT max(songCardId) + 1 FROM songCard), g.songId, p.path, 0
FROM _exc2_card_path p JOIN songGameIdentifier g ON g.gameIdentifier = p.code
WHERE p.code = '913';

INSERT INTO songCardVersion (songCardId, versionId, operationId, internalDescription)
SELECT c.songCardId, v.versionId, o.operationId, NULL
FROM _exc2_card_path p JOIN songCard c USING (path)
JOIN _exc2_version v ON v.key IN ('Exceed 2', 'Zero')
JOIN operation o ON o.internalTitle = CASE v.key WHEN 'Exceed 2' THEN 'INSERT' ELSE 'DELETE' END
WHERE p.code = '913';

-- Reuse the existing 2nd Hidden Remix card from the song's 2nd debut.
INSERT INTO songCardVersion (songCardId, versionId, operationId, internalDescription)
SELECT c.songCardId, v.versionId, o.operationId, NULL
FROM songGameIdentifier g JOIN songCard c USING (songId)
JOIN _exc2_version v ON v.key = '2nd'
JOIN operation o ON o.internalTitle = 'INSERT'
WHERE g.gameIdentifier = 'B54' AND c.path = '/img/card/DB54.png';

-- Keep the later 197/197 reading and use the H2 range for the early release.
INSERT INTO songBpm (songBpmId, songId, bpmMin, bpmMax)
SELECT (SELECT max(songBpmId) + 1 FROM songBpm), g.songId, 196.3, 197.5
FROM songGameIdentifier g WHERE g.gameIdentifier = '913';

WITH bpms(code, bpmMin, bpmMax) AS (
    VALUES
        ('820', 140,   202),
        ('913', 196.3, 197.5)
)
INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT b.songBpmId, b.songId, v.versionId
FROM bpms x JOIN songGameIdentifier g ON g.gameIdentifier = x.code
JOIN songBpm b ON b.songId = g.songId AND b.bpmMin = x.bpmMin AND b.bpmMax = x.bpmMax
JOIN _exc2_version v ON v.key = 'Exceed 2';

-- 324 (Mix 3-3) and B56 are the same remix, with different menu identifiers.
INSERT INTO songGameIdentifier (songGameIdentifierId, songId, gameIdentifier)
SELECT (SELECT max(songGameIdentifierId) + 1 FROM songGameIdentifier), g.songId, '324'
FROM songGameIdentifier g WHERE g.gameIdentifier = 'B56';

WITH events(versionKey, operationTitle) AS (
    VALUES
        ('3rd',   'INSERT'),
        ('Extra', 'DELETE')
)
INSERT INTO songGameIdentifierVersion (songGameIdentifierId, versionId, operationId, internalDescription)
SELECT g.songGameIdentifierId, v.versionId, o.operationId, NULL
FROM songGameIdentifier g CROSS JOIN events e
JOIN _exc2_version v ON v.key = e.versionKey
JOIN operation o ON o.internalTitle = e.operationTitle
WHERE g.gameIdentifier = '324';

UPDATE songGameIdentifierVersion
SET versionId = (SELECT versionId FROM _exc2_version WHERE key = 'Exceed 2')
WHERE songGameIdentifierId = (SELECT songGameIdentifierId FROM songGameIdentifier WHERE gameIdentifier = 'B56')
  AND versionId = (SELECT versionId FROM _exc2_version WHERE key = '3rd');

-- The contemporary change list describes D Gang Crazy as altered in Exceed 2.
-- Its displayed C9 did not change; the identity of later restorations is uncertain.
INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, v.versionId, o.operationId, 'The Crazy pattern was revised in Exceed 2.'
FROM songGameIdentifier g JOIN chart c USING (songId)
JOIN chartRatingVersion rv USING (chartId) JOIN chartRating r USING (chartId, chartRatingId)
JOIN mode m ON m.modeId = r.modeId AND m.internalTitle = 'Single'
JOIN difficulty d ON d.difficultyId = r.difficultyId AND d.internalTitle = '09'
JOIN _exc2_version v ON v.key = 'Exceed 2'
JOIN _exc2_version src ON src.key = 'Exceed' AND src.versionId = rv.versionId
JOIN operation o ON o.internalTitle = 'UPDATE'
WHERE g.gameIdentifier = '807'
  AND EXISTS (
      SELECT 1 FROM chartLabel cl JOIN label l USING (labelId)
      WHERE cl.chartId = c.chartId AND l.internalTitle = 'CRAZY'
  );

-- Raw was played automatically after the two qualifying scores, not selected.
UPDATE songVersion
SET internalDescription = 'Exceed 2: automatic Remix Station bonus after earning S on both songs in the same credit; not selectable.'
WHERE songId = (SELECT songId FROM songGameIdentifier WHERE gameIdentifier = '001')
  AND versionId = (SELECT versionId FROM _exc2_version WHERE key = 'Exceed 2');

DROP TABLE _exc2_existing_korean;
DROP TABLE _exc2_early_crazy;
DROP TABLE _exc2_obg_chart;
DROP TABLE _exc2_chart_ids;
DROP TABLE _exc2_song_ids;
DROP TABLE _exc2_title;
DROP VIEW _exc2_chart_tags;
DROP VIEW _exc2_chart_keys;
DROP TABLE _exc2_chart_event;
DROP VIEW _exc2_observed;
DROP TABLE _exc2_slot;
DROP TABLE _exc2_snapshot;
DROP TABLE _exc2_history;
DROP TABLE _exc2_unlock;
DROP VIEW _exc2_credits;
DROP VIEW _exc2_card_path;
DROP TABLE _exc2_track;
DROP TABLE _exc2_version;
DROP TABLE _exc2_chain;
DROP TABLE _exc2_release;

COMMIT;
