-- Iteration 01: backfill NX2 Arcade and Special Zone after 00 NXA arcade history.sql.
-- Pump Haven song lists (early mixes, Exceed–Zero, NX, NX2/NXA):
-- https://web.archive.org/web/20200123070009/http://www.ph-online.net/html/ph_songlist1.html
-- https://web.archive.org/web/20200128132832/http://www.ph-online.net/html/ph_songlist2.html
-- https://web.archive.org/web/20200122221553/http://www.ph-online.net/html/ph_songlist3.html
-- https://web.archive.org/web/20200220213317/http://www.ph-online.net/html/ph_songlist4.html
-- https://web.archive.org/web/20200220213312/http://www.ph-online.net/html/ph_mixapplist.html
-- NX2 song list: https://zenius-i-vanisher.com/v5.2/thread?threadid=684
-- NX2 unlock guide: https://doczz.net/doc/5481253/nx2-missions-booklet
-- Korean titles and cuts: https://m.namu.moe/w/펌프%20잇%20업%20NX2
-- Chinese NX2 (Andamiro and Bao Hui): https://web.archive.org/web/20101204150621id_/http://www.amunion.com/product/29431.html
-- Chart credits: VKIM and BOSS_PIUVN video descriptions; JKD's own list:
-- https://m.blog.naver.com/pumpddr1/220106010463
-- Turbo Remix Double debut: https://m.namu.moe/w/펌프%20잇%20업%202nd#s-2.1, https://youtu.be/y-3HDYatxKs
-- Turbo Remix Single/Hard rating history: https://youtu.be/rQFkIsUo6uU
-- NX2 unlocks for So and Monkey Fingers Full: https://youtu.be/CfXikMLcPz4, https://youtu.be/CUDmBtTPpfM
-- Fire (D29 / ED29) was mission-only in NX and selectable only as Another in NX2:
-- https://youtu.be/fUjjee_1GmU?t=1265; credits: https://youtu.be/yrE5_-V4X5I, https://youtu.be/udLXE6YDUeM, https://youtu.be/91ax9cjxIwI
-- Chart revisions: https://youtu.be/9F9i4IonyTw, https://youtu.be/lN7VDFtgbZk,
-- https://youtu.be/afizZfxWW_c, https://youtu.be/K1WC_CsHBb0
-- Apply once after 00: sqlite3 -bail DATABASE < FILE

BEGIN IMMEDIATE;

CREATE TEMP TABLE _nx2_release(key TEXT PRIMARY KEY, mixTitle TEXT NOT NULL, versionTitle TEXT NOT NULL);
INSERT INTO _nx2_release VALUES
    ('1st',        'The 1st Dance Floor',   'default'),
    ('2nd',        '2nd Ultimate Remix',    'default'),
    ('3rd',        '3rd O.B.G',             'default'),
    ('Collection', 'The Collection',        'default'),
    ('Extra',      'Extra',                 'default'),
    ('Premiere',   'The Premiere',          'default'),
    ('PREX',       'The Prex',              'default'),
    ('Rebirth',    'The Rebirth',           'default'),
    ('PREX 3',     'The Prex 3',            'default'),
    ('Exceed',     'Exceed',                'default'),
    ('Exceed 2',   'Exceed 2',              'default'),
    ('Zero',       'Zero',                  'default'),
    ('NX',         'NX / New Xenesis',      '1.05'),
    ('NX2',        'NX2 / Next Xenesis',    'default'),
    ('NXA',        'NX Absolute',           'default');

CREATE TEMP TABLE _nx2_chain AS
WITH RECURSIVE ancestors(versionId, parentVersionId, depth) AS (
    SELECT v.versionId, v.parentVersionId, 0
    FROM version v JOIN mix m USING (mixId)
    WHERE m.internalTitle = 'NX Absolute' AND v.internalTitle = 'default'
    UNION ALL
    SELECT v.versionId, v.parentVersionId, a.depth + 1
    FROM ancestors a JOIN version v ON v.versionId = a.parentVersionId
)
SELECT versionId, -depth AS position FROM ancestors;

CREATE TEMP TABLE _nx2_version(key TEXT PRIMARY KEY, versionId INTEGER NOT NULL, position INTEGER NOT NULL);
INSERT OR ROLLBACK INTO _nx2_version
SELECT r.key, v.versionId, c.position
FROM _nx2_release r
LEFT JOIN mix m ON m.internalTitle = r.mixTitle
LEFT JOIN version v ON v.mixId = m.mixId AND v.internalTitle = r.versionTitle
LEFT JOIN _nx2_chain c USING (versionId);

CREATE TEMP TABLE _nx2_track(
    code TEXT PRIMARY KEY, title TEXT NOT NULL, cutTitle TEXT NOT NULL,
    categoryTitle TEXT NOT NULL, bpm REAL NOT NULL, debut TEXT NOT NULL,
    artists TEXT NOT NULL
);
INSERT INTO _nx2_track VALUES
    ('902',  'Circus Magic',                      'Arcade',    'K-POP',          141, 'Extra',    '["Crying Nut"]'),
    ('A15',  'Essa Maneira',                      'Arcade',    'WORLD MUSIC',    150, 'Exceed',   '["Kaoma"]'),
    ('A17',  'La Cubanita',                       'Arcade',    'WORLD MUSIC',    120, 'Exceed',   '["Los Niños de Sara"]'),
    ('A18',  'Shake It Up',                       'Arcade',    'WORLD MUSIC',    120, 'Exceed',   '["ROD"]'),
    ('A20',  'Power of Dream',                    'Arcade',    'WORLD MUSIC',    122, 'Exceed',   '["Victoria"]'),
    ('A21',  'Watch Out',                         'Arcade',    'WORLD MUSIC',    109, 'Exceed',   '["Victoria"]'),
    ('A23',  'Soca Make Yuh Ram Ram',             'Arcade',    'WORLD MUSIC',    108, 'Exceed',   '["General Grant"]'),
    ('B03',  'Pray',                              'Arcade',    'K-POP',          122, 'Exceed 2', '["Som2"]'),
    ('B09',  'Typhoon',                           'Arcade',    'K-POP',          112, 'Exceed 2', '["Lee Hyun Do"]'),
    ('B20',  'Le Code de Bonne Conduite',         'Arcade',    'WORLD MUSIC',    171, 'Exceed 2', '["Manresa"]'),
    ('C08',  'Emergency',                         'Arcade',    'K-POP',          110, 'Zero',     '["Drunken Tiger"]'),
    ('C10',  'Wuthering Heights',                 'Arcade',    'K-POP',          138, 'Zero',     '["Eugene"]'),
    ('C11',  'Do It Yourself',                    'Arcade',    'K-POP',          106, 'Zero',     '["LazyBone"]'),
    ('C12',  'What''s Going On?',                 'Arcade',    'K-POP',          130, 'Zero',     '["Turtles"]'),
    ('C16',  'Footprints',                        'Arcade',    'K-POP',          135, 'Zero',     '["T.O"]'),
    ('C17',  'Oh My!',                            'Arcade',    'K-POP',          112, 'Zero',     '["Jang Yoon Jung"]'),
    ('C20',  'Turn Around',                       'Arcade',    'K-POP',          113, 'Zero',     '["Mina"]'),
    ('D04',  'Go Back',                           'Arcade',    'K-POP',          112, 'NX',       '["Dynamic Duo"]'),
    ('D07',  'U Inside My Dim Memory',            'Arcade',    'K-POP',          118, 'NX',       '["Hyun Jin Young","Yahpp"]'),
    ('D08',  'Free!',                             'Arcade',    'K-POP',        174.6, 'NX',       '["Jiny"]'),
    ('D09',  'Lovely',                            'Arcade',    'K-POP',          188, 'NX',       '["Kim Jong Kook"]'),
    ('D10',  'Terminal Depository',               'Arcade',    'K-POP',          138, 'NX',       '["Ururbu Project"]'),
    ('D13',  'Handsome Character That Pass',      'Arcade',    'K-POP',          125, 'NX',       '["May"]'),
    ('D19',  'Hyun Jin Young Go Jin Young Go',    'Arcade',    'K-POP',          150, 'NX',       '["Hyun Jin Young"]'),
    ('D20',  'My Brother Is Street Singer',       'Arcade',    'K-POP',          129, 'NX',       '["Park Hyang Lim","Yahpp"]'),
    ('D21',  'So',                                'Arcade',    'K-POP',          138, 'NX',       '["Typhoon"]'),
    ('D22',  'Hold the Line',                     'Arcade',    'K-POP',          126, 'NX',       '["Cho PD","Brown Eyed Girls"]'),
    ('D29',  'Fire',                              'Arcade',    'ORIGINAL',       136, 'NX2',      '["Yahpp"]'),
    ('D33',  'Pop House Remix',                   'Remix',     'WORLD MUSIC',  130.5, 'NX',       '["Kristeen","Scoop","Fresno"]'),
    ('D38',  'U Inside My Dim Memory',            'Full Song', 'K-POP',          118, 'NX',       '["Hyun Jin Young","Yahpp"]'),
    ('D39',  'Fire',                              'Full Song', 'ORIGINAL',       136, 'NX',       '["Yahpp"]'),
    ('D40',  'Lovely',                            'Full Song', 'K-POP',          188, 'NX',       '["Kim Jong Kook"]'),
    ('D43',  'Hold the Line',                     'Full Song', 'K-POP',          126, 'NX',       '["Cho PD","Brown Eyed Girls"]'),
    ('DB30', 'Deux Remix',                        'Remix',     'K-POP',        119.5, 'Exceed 2', '["DEUX"]'),
    ('DB53', 'Turbo Remix',                       'Remix',     'K-POP',        147.7, '1st',      '["Turbo"]'),
    ('DB55', 'Drunken Family Remix',              'Remix',     'K-POP',           95, '2nd',      '["Drunken Tiger","Honey Family"]'),
    ('DC42', 'Zero K-Hip Hop Remix',              'Remix',     'K-POP',          110, 'Zero',     '["Drunken Tiger","JTL","Perry","Eun Ji Won"]'),
    ('E56',  'Astral Song',                       'Full Song', 'K-POP',            0, 'NX2',      '["Crying Nut"]'),
    ('E58',  'No Despair',                        'Full Song', 'K-POP',          160, 'NX2',      '["Hot Potato"]'),
    ('E59',  'NX2 K-Pop Remix 3',                 'Remix',     'K-POP',          112, 'NX2',      '["Lee Hyun Do","Som2"]'),
    ('E70',  'It''s My Business',                 'Full Song', 'K-POP',          200, 'NX2',      '["Taiji Boys"]'),
    ('E71',  'Very Old Couples',                  'Full Song', 'K-POP',          121, 'NX2',      '["015B"]'),
    ('E73',  'Feel the Soul',                     'Full Song', 'K-POP',       187.08, 'NX2',      '["Seo Taiji"]'),
    ('E92',  'Fist of Fury',                      'Arcade',    'WORLD MUSIC',     92, 'NX2',      '["Show Lo"]'),
    ('E93',  'Long Live the Chinese',             'Arcade',    'WORLD MUSIC',    140, 'NX2',      '["Wang Leehom"]'),
    ('E94',  'Fire',                              'Arcade',    'WORLD MUSIC',    125, 'NX2',      '["Karen Mok"]'),
    ('E95',  'Wild Game',                         'Arcade',    'WORLD MUSIC',    139, 'NX2',      '["Jolin Tsai"]'),
    ('E96',  'One Last Chance',                   'Arcade',    'WORLD MUSIC',    100, 'NX2',      '["ENERGY"]'),
    ('E97',  'Mechanical Doll',                   'Arcade',    'WORLD MUSIC',    106, 'NX2',      '["Show Lo"]'),
    ('E99',  'Take It Off',                       'Arcade',    'WORLD MUSIC',    132, 'NX2',      '["Alex To"]');

CREATE TEMP TABLE _nx2_title(code TEXT NOT NULL, languageTitle TEXT NOT NULL, title TEXT NOT NULL,
                            PRIMARY KEY (code, languageTitle));
INSERT INTO _nx2_title SELECT code, 'English', title FROM _nx2_track;
INSERT INTO _nx2_title VALUES
    ('902',  'Korean', '서커스 매직 유랑단'),
    ('A15',  'Korean', '에사 마네이라'),
    ('A17',  'Korean', '라 쿠바니타'),
    ('A18',  'Korean', '셰이크 잇 업'),
    ('A20',  'Korean', '파워 오브 드림'),
    ('A21',  'Korean', '워치 아웃'),
    ('A23',  'Korean', '소카 메이크 유 램 램'),
    ('B03',  'Korean', '바래'),
    ('B09',  'Korean', '폭풍'),
    ('B20',  'Korean', '레 꼬드 드 봉 꽁듀와뜨'),
    ('C08',  'Korean', '긴급상황'),
    ('C10',  'Korean', '폭풍의 언덕'),
    ('C11',  'Korean', '두 잇 유어 셀프'),
    ('C12',  'Korean', '왜 이래'),
    ('C16',  'Korean', '발자국'),
    ('C17',  'Korean', '어머나'),
    ('C20',  'Korean', '돌아'),
    ('D04',  'Korean', '고백'),
    ('D07',  'Korean', '흐린 기억속의 그대'),
    ('D08',  'Korean', '자유로와'),
    ('D09',  'Korean', '사랑스러워'),
    ('D10',  'Korean', '종점 보관소'),
    ('D13',  'Korean', '지나가던 꽃미남 캐릭터다'),
    ('D19',  'Korean', '현진영 GO! 진영 GO!'),
    ('D20',  'Korean', '오빠는 풍각쟁이야'),
    ('D21',  'Korean', '그래서'),
    ('D22',  'Korean', '홀드 더 라인'),
    ('D29',  'Korean', '불놀이야'),
    ('D33',  'Korean', '팝 하우스 믹스'),
    ('D38',  'Korean', '흐린 기억속의 그대'),
    ('D39',  'Korean', '불놀이야'),
    ('D40',  'Korean', '사랑스러워'),
    ('D43',  'Korean', '홀드 더 라인'),
    ('DB30', 'Korean', '익시드 2 듀스 리믹스'),
    ('DB53', 'Korean', '터보 리믹스'),
    ('DB55', 'Korean', '드렁큰 패밀리 리믹스'),
    ('DC42', 'Korean', '가요 힙합 믹스'),
    ('E56',  'Korean', '신기한 노래'),
    ('E58',  'Korean', '좌절금지'),
    ('E59',  'Korean', 'NX2 가요 리믹스 3'),
    ('E70',  'Korean', '내 맘이야'),
    ('E71',  'Korean', '아주 오래된 연인들'),
    ('E73',  'Korean', '필 더 소울'),
    ('E92',  'Korean', '정무문'),
    ('E93',  'Korean', '화인만세'),
    ('E94',  'Korean', '파이어'),
    ('E95',  'Korean', '야만유희'),
    ('E96',  'Korean', '원 라스트 찬스'),
    ('E97',  'Korean', '기기왜왜'),
    ('E99',  'Korean', '탈도');

-- E56's Full Song BPM is not known; Pump Haven estimates ~190.
-- Pump Haven H1, H2 and H3 use different codes for the same four remixes.
CREATE TEMP TABLE _nx2_code_event(
    code TEXT NOT NULL, gameIdentifier TEXT NOT NULL, versionKey TEXT NOT NULL, operationTitle TEXT NOT NULL,
    PRIMARY KEY (code, gameIdentifier, versionKey)
);
INSERT INTO _nx2_code_event VALUES
    ('DB30', 'B30',  'Exceed 2', 'INSERT'),
    ('DB30', 'B30',  'NX',       'DELETE'),
    ('DB30', 'DB30', 'NX',       'INSERT'),
    ('DB53', '119',  '1st',      'INSERT'),
    ('DB53', '119',  'Exceed 2', 'DELETE'),
    ('DB53', 'B53',  'Exceed 2', 'INSERT'),
    ('DB53', 'B53',  'NX',       'DELETE'),
    ('DB53', 'DB53', 'NX',       'INSERT'),
    ('DB55', '221',  '2nd',      'INSERT'),
    ('DB55', '221',  'Exceed 2', 'DELETE'),
    ('DB55', 'B55',  'Exceed 2', 'INSERT'),
    ('DB55', 'B55',  'NX',       'DELETE'),
    ('DB55', 'DB55', 'NX',       'INSERT'),
    ('DC42', 'C42',  'Zero',     'INSERT'),
    ('DC42', 'C42',  'NX',       'DELETE'),
    ('DC42', 'DC42', 'NX',       'INSERT');

CREATE TEMP TABLE _nx2_guard(missingPrerequisite INTEGER NOT NULL, duplicateCode INTEGER NOT NULL);
CREATE TEMP TRIGGER _nx2_stop BEFORE INSERT ON _nx2_guard
BEGIN
    SELECT CASE
        WHEN NEW.missingPrerequisite THEN RAISE(ROLLBACK, 'NX2 backfill: apply iteration 00 first')
        WHEN NEW.duplicateCode THEN RAISE(ROLLBACK, 'NX2 backfill: song codes already exist; use the previous database')
    END;
END;
INSERT INTO _nx2_guard
SELECT NOT EXISTS (SELECT 1 FROM songGameIdentifier WHERE gameIdentifier = 'F57'),
       EXISTS (
           SELECT 1 FROM songGameIdentifier g
           WHERE upper(g.gameIdentifier) IN (
               SELECT code FROM _nx2_track
               UNION SELECT gameIdentifier FROM _nx2_code_event
               UNION SELECT 'ED29'
           )
       );
DROP TABLE _nx2_guard;

CREATE TEMP TABLE _nx2_history(code TEXT NOT NULL, versionKey TEXT NOT NULL, operationTitle TEXT NOT NULL,
                               description TEXT, PRIMARY KEY(code,versionKey));
INSERT INTO _nx2_history SELECT code, debut, 'INSERT', NULL FROM _nx2_track;
INSERT INTO _nx2_history VALUES
    ('902',  'Premiere',   'DELETE', NULL),
    ('902',  'PREX',       'REVIVE', NULL),
    ('902',  'Rebirth',    'DELETE', NULL),
    ('902',  'PREX 3',     'REVIVE', NULL),
    ('B03',  'Zero',       'DELETE', NULL),
    ('B03',  'NX',         'REVIVE', NULL),
    ('DB53', '3rd',        'DELETE', NULL),
    ('DB53', 'Collection', 'REVIVE', NULL),
    ('DB53', 'Premiere',   'DELETE', NULL),
    ('DB53', 'Exceed 2',   'REVIVE', NULL),
    ('DB55', '3rd',        'DELETE', NULL),
    ('DB55', 'Collection', 'REVIVE', NULL),
    ('DB55', 'Premiere',   'DELETE', NULL),
    ('DB55', 'Exceed 2',   'REVIVE', NULL);
INSERT INTO _nx2_history
SELECT code, 'NXA', 'DELETE',
       CASE WHEN code IN ('D21','E70','E73') THEN 'NXA: WorldMax only'
            WHEN code IN ('E92','E93') THEN 'NXA: Easy Station only' END
FROM _nx2_track;

CREATE TEMP TABLE _nx2_slot(
    key TEXT PRIMARY KEY, labelTitle TEXT, modeTitle TEXT NOT NULL, another INTEGER NOT NULL
);
INSERT INTO _nx2_slot VALUES
    ('N',   'NORMAL',    'Single', 0),
    ('H',   'HARD',      'Single', 0),
    ('C',   'CRAZY',     'Single', 0),
    ('FS',  'FREESTYLE', 'Double', 0),
    ('NM',  'NIGHTMARE', 'Double', 0),
    ('AN',  'NORMAL',    'Single', 1),
    ('AH',  'HARD',      'Single', 1),
    ('AC',  'CRAZY',     'Single', 1),
    ('AF',  'FREESTYLE', 'Double', 1),
    ('AM',  'NIGHTMARE', 'Double', 1),
    ('D',   NULL,        'Double', 0),
    ('R',   NULL,        'Single', 0),
    ('RD',  NULL,        'Double', 0),
    ('C2',  'CRAZY',     'Single', 0),
    ('C3',  'CRAZY',     'Single', 0),
    ('FS2', 'FREESTYLE', 'Double', 0),
    ('NM2', 'NIGHTMARE', 'Double', 0);

CREATE TEMP TABLE _nx2_snapshot(
    code TEXT NOT NULL, versionKey TEXT NOT NULL,
    normal TEXT, hard TEXT, crazy TEXT, freestyle TEXT, nightmare TEXT,
    anotherNormal TEXT, anotherHard TEXT, anotherCrazy TEXT, anotherFreestyle TEXT, anotherNightmare TEXT,
    oldDouble TEXT, remix TEXT, remixDouble TEXT, revisedCrazy TEXT,
    PRIMARY KEY (code, versionKey)
);

INSERT INTO _nx2_snapshot (code, versionKey, hard, oldDouble, remix, remixDouble) VALUES
    ('902',  'Extra',    7,    8, NULL, NULL),
    ('DB53', '1st',   NULL, NULL,    7, NULL),
    ('DB53', '2nd',   NULL, NULL,    7,    7),
    ('DB55', '2nd',   NULL, NULL,    5,    5);

INSERT INTO _nx2_snapshot
    (code, versionKey, normal, hard, crazy, freestyle, nightmare, anotherCrazy, anotherFreestyle, anotherNightmare)
VALUES
    ('902',  'PREX 3',   NULL,    7,    7,    8, NULL, NULL, NULL, NULL),
    ('902',  'Exceed',      3,    6,   11,    5, NULL, NULL, NULL, NULL),
    ('902',  'Exceed 2',    4,    7,    9,    8, NULL, NULL, NULL, NULL),
    ('902',  'Zero',     NULL, NULL, NULL, NULL, NULL, NULL, NULL, '??'),
    ('902',  'NX',          3,    8,   14,    9, NULL, NULL, NULL,   15),
    ('A15',  'Exceed',      3,    5,    8,    5,   12, NULL, NULL, NULL),
    ('A15',  'Exceed 2',    2,    6,    9,    7,   12, NULL, NULL, NULL),
    ('A15',  'Zero',        2,    6,   12,    7,   13, NULL, NULL, NULL),
    ('A15',  'NX',          3,    7,   13,    9,   14, NULL, NULL, NULL),
    ('A17',  'Exceed',      2,    5,    7,    6,   14, NULL, NULL, NULL),
    ('A17',  'Exceed 2',    2,    6,   12,    7,   13, NULL, NULL, NULL),
    ('A17',  'NX',          4,    9,   13,   10,   15, NULL, NULL, NULL),
    ('A18',  'Exceed',      3,    6,   10,    7,   14, NULL, NULL, NULL),
    ('A18',  'Exceed 2',    2,    7,   14,    7,   18, NULL, NULL, NULL),
    ('A18',  'Zero',        2,    7,   14,    7,   19, NULL, NULL, NULL),
    ('A18',  'NX',          4,    9,   15,    3,   18,   15, NULL,   18),
    ('A20',  'Exceed',      1,    5,   13,    4,   14, NULL, NULL, NULL),
    ('A20',  'Exceed 2',    1,    6,   13,    5,   14, NULL, NULL, NULL),
    ('A20',  'Zero',        1,    6,   14,    5,   15, NULL, NULL, NULL),
    ('A20',  'NX',          1,    7,   14,    6,   15, NULL, NULL, NULL),
    ('A21',  'Exceed',      2,    4,   11,    5,   12, NULL, NULL, NULL),
    ('A21',  'Exceed 2',    2,    5,   11,    7,   12, NULL, NULL, NULL),
    ('A21',  'NX',          3,    6,   10,    6,   12, NULL, NULL, NULL),
    ('A23',  'Exceed',      3,    5,    9,    4,    8, NULL, NULL, NULL),
    ('A23',  'Exceed 2',    2,    5,    9,    6,   10, NULL, NULL, NULL),
    ('A23',  'NX',          3,    5,   10,    5,   12, NULL, NULL, NULL),
    ('B03',  'Exceed 2',    2,    5,    8,    4,   11, NULL, NULL, NULL),
    ('B03',  'NX',          2,    4,    9,    4,   11, NULL, NULL, NULL),
    ('B09',  'Exceed 2',    2,    6,   11,    6,   14, NULL, NULL, NULL),
    ('B09',  'Zero',        3,    6,   11,    6,   14, NULL, NULL, NULL),
    ('B09',  'NX',          2,    5,   10,    5,   13, NULL, NULL, NULL),
    ('B20',  'Exceed 2',    4,    7,   10,    8,   15, NULL, NULL, NULL),
    ('B20',  'NX',          4,    5,   12,    8,   15, NULL, NULL, NULL),
    ('C08',  'Zero',        3,    4,   12,    6,   15, NULL, NULL, NULL),
    ('C08',  'NX',          2,    5,   12,    5,   14, NULL, NULL, NULL),
    ('C10',  'Zero',        2,    4, NULL,    3, NULL, NULL, NULL, NULL),
    ('C11',  'Zero',     NULL,    6,   13,    7,   14, NULL, NULL, '??'),
    ('C11',  'NX',       NULL,    6,   13,    7,   14, NULL, NULL,   16),
    ('C12',  'Zero',        3,    2,    7,    5,    9, NULL, NULL, NULL),
    ('C12',  'NX',          3,    3,    7,    5,    8, NULL, NULL, NULL),
    ('C16',  'Zero',     NULL,    5,   12,    5,   13, NULL, NULL, NULL),
    ('C16',  'NX',       NULL,    5,   11,    5,   11, NULL, NULL, NULL),
    ('C17',  'Zero',        3,    4,    9,    5,   10, NULL, NULL, NULL),
    ('C17',  'NX',          2,    4,   10,    4,   11, NULL, NULL, NULL),
    ('C20',  'Zero',        3,    5,   11,    5,   14, NULL, NULL, NULL),
    ('C20',  'NX',          2,    4,   13,    5,   14, NULL, NULL, NULL),
    ('D04',  'NX',          1,    4,    8,    4,   10, NULL, NULL, NULL),
    ('D07',  'NX',          3,    6,   14,    4,   17, NULL,    5, NULL),
    ('D08',  'NX',          4,    7,   15,    8,   17, NULL, NULL, NULL),
    ('D09',  'NX',          4,    5,   12,    4,   13, NULL, NULL, NULL),
    ('D10',  'NX',          3,    6,   13,    5,   15, NULL, NULL, NULL),
    ('D13',  'NX',          1,    4,   17,    3,   15, NULL, NULL, NULL),
    ('D19',  'NX',          2,    3,   18,    6,   18, NULL, NULL, NULL),
    ('D20',  'NX',          2,    5,   11,    3,   13, NULL, NULL, NULL),
    ('D21',  'NX',          1,    6,   12,    2,   12, NULL, NULL, NULL),
    ('D22',  'NX',          2,    4,   12,    4,   14, NULL, NULL, NULL),
    ('D33',  'NX',       NULL,    8,   14, NULL,   15, NULL, NULL, NULL),
    ('D38',  'NX',       NULL,    8,   14,    9,   15, NULL, NULL, NULL),
    ('D39',  'NX',       NULL, NULL,   17, NULL,   19, NULL, NULL, NULL),
    ('D40',  'NX',       NULL,    5, NULL,    6, NULL, NULL, NULL, NULL),
    ('D43',  'NX',       NULL,    7,   15,    8,   17, NULL, NULL, NULL),
    ('DB30', 'Exceed 2', NULL,    6,   15,    7, NULL, NULL, NULL, NULL),
    ('DB30', 'NX',       NULL,    7,   14,    7, NULL, NULL, NULL, NULL),
    ('DB53', 'Exceed 2', NULL,    8,   14,   10, NULL, NULL, NULL, NULL),
    ('DB53', 'Zero',     NULL,    8,   14,   10, NULL, NULL, NULL, NULL),
    ('DB53', 'NX',       NULL,    9,   11,   11, NULL, NULL, NULL, NULL),
    ('DB55', 'Exceed 2', NULL,    5,    6,    5, NULL, NULL, NULL, NULL),
    ('DB55', 'NX',       NULL,    6,    7,    6, NULL, NULL, NULL, NULL),
    ('DC42', 'Zero',     NULL,    7,   13,    6, NULL, NULL, NULL, NULL),
    ('DC42', 'NX',       NULL,    8,   14,    7, NULL, NULL, NULL, NULL);

-- D13's original Crazy was revised in NX2; keep the two Crazy charts separate.
INSERT INTO _nx2_snapshot
    (code, versionKey, normal, hard, crazy, freestyle, nightmare,
     anotherNormal, anotherHard, anotherCrazy, anotherFreestyle, anotherNightmare, revisedCrazy)
VALUES
    ('902',  'NX2',    3,    8,   14,    9, NULL, NULL, NULL, NULL, NULL, NULL, NULL),
    ('A15',  'NX2',    3,    7,   13,    9,   14, NULL, NULL, NULL, NULL, NULL, NULL),
    ('A17',  'NX2',    4,    9,   13,   10,   16, NULL, NULL, NULL, NULL, NULL, NULL),
    ('A18',  'NX2',    4,    9,   15,    3,   19, NULL, NULL, NULL, NULL, NULL, NULL),
    ('A20',  'NX2',    1,    7,   14,    6,   15, NULL, NULL, NULL, NULL, NULL, NULL),
    ('A21',  'NX2',    3,    6,   10,    6,   12, NULL, NULL, NULL, NULL, NULL, NULL),
    ('A23',  'NX2',    3,    5,   10,    5,   12, NULL, NULL, NULL, NULL, NULL, NULL),
    ('B03',  'NX2',    2,    4,    9,    4,   11, NULL, NULL, NULL, NULL, NULL, NULL),
    ('B09',  'NX2',    2,    5,   10,    5,   13, NULL, NULL, NULL, NULL, NULL, NULL),
    ('B20',  'NX2',    4,    5,   12,    8,   15, NULL, NULL, NULL, NULL, NULL, NULL),
    ('C08',  'NX2',    2,    5,   12,    5,   14, NULL, NULL, NULL, NULL, NULL, NULL),
    ('C10',  'NX2',    2,    4, NULL,    3, NULL, NULL, NULL, NULL, NULL, NULL, NULL),
    ('C11',  'NX2', NULL,    6,   13,    7,   14, NULL, NULL, NULL, NULL,   17, NULL),
    ('C12',  'NX2',    3,    3,    7,    5,    8, NULL, NULL, NULL, NULL, NULL, NULL),
    ('C16',  'NX2', NULL,    5,   11,    5,   11, NULL, NULL, NULL, NULL, NULL, NULL),
    ('C17',  'NX2',    2,    4,   10,    4,   11, NULL, NULL, NULL, NULL, NULL, NULL),
    ('C20',  'NX2',    2,    4,   13,    5,   14, NULL, NULL, NULL, NULL, NULL, NULL),
    ('D04',  'NX2',    1,    4,    9,    4,   10, NULL, NULL, NULL, NULL, NULL, NULL),
    ('D07',  'NX2',    3,    6,   14,    4,   18, NULL, NULL, NULL, NULL, NULL, NULL),
    ('D08',  'NX2',    4,    7,   15,    8,   18, NULL, NULL, NULL,    5, NULL, NULL),
    ('D09',  'NX2',    4,    5,   12,    4,   13, NULL, NULL, NULL, NULL, NULL, NULL),
    ('D10',  'NX2',    3,    6,   13,    5,   16, NULL, NULL, NULL, NULL, NULL, NULL),
    ('D13',  'NX2',    2,    4, NULL,    3,   15, NULL, NULL,   13, NULL,   14,   18),
    ('D19',  'NX2',    3,    6,   19,    6,   20, NULL, NULL, NULL, NULL, NULL, NULL),
    ('D20',  'NX2',    2,    5,   11,    3,   13, NULL, NULL, NULL, NULL, NULL, NULL),
    ('D21',  'NX2',    1,    6,   12,    2,   12,   12,   13,   15,   14,   16, NULL),
    ('D22',  'NX2',    2,    4,   12,    4,   14, NULL, NULL, NULL, NULL, NULL, NULL),
    ('D29',  'NX2', NULL, NULL, NULL, NULL, NULL, NULL,   12,   15,   13,   15, NULL),
    ('D33',  'NX2', NULL,    8,   15, NULL,   16, NULL, NULL, NULL, NULL, NULL, NULL),
    ('D38',  'NX2', NULL,    9,   15,   10,   19, NULL, NULL, NULL, NULL, NULL, NULL),
    ('D39',  'NX2', NULL, NULL,   19, NULL,   20, NULL, NULL, NULL, NULL, NULL, NULL),
    ('D40',  'NX2', NULL,    6, NULL,    7, NULL, NULL, NULL, NULL, NULL, NULL, NULL),
    ('D43',  'NX2', NULL,    7,   16,    8,   18, NULL, NULL, NULL, NULL, NULL, NULL),
    ('DB30', 'NX2', NULL,    7,   14,    8, NULL, NULL, NULL, NULL, NULL, NULL, NULL),
    ('DB53', 'NX2', NULL,    9,   12,   10, NULL, NULL, NULL, NULL, NULL, NULL, NULL),
    ('DB55', 'NX2', NULL,    6,    7,    6, NULL, NULL, NULL, NULL, NULL, NULL, NULL),
    ('DC42', 'NX2', NULL,    8,   14,    7, NULL, NULL, NULL, NULL, NULL, NULL, NULL),
    ('E56',  'NX2', NULL,    8, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL),
    ('E58',  'NX2', NULL,    7,   18, NULL,   20, NULL, NULL, NULL, NULL, NULL, NULL),
    ('E59',  'NX2', NULL,    7,   13, NULL,   13, NULL, NULL, NULL, NULL, NULL, NULL),
    ('E70',  'NX2', NULL,    8,   19, NULL,   20, NULL, NULL, NULL, NULL, NULL, NULL),
    ('E71',  'NX2', NULL,    6,   14, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL),
    ('E73',  'NX2', NULL, NULL,   18, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL),
    ('E92',  'NX2',    1,    6,   11,    4,   15, NULL, NULL, NULL, NULL, NULL, NULL),
    ('E93',  'NX2',    2,    6,   10,    4,   15, NULL, NULL, NULL, NULL, NULL, NULL),
    ('E94',  'NX2',    2,    6,   11,    3,   14, NULL, NULL, NULL, NULL, NULL, NULL),
    ('E95',  'NX2',    3,    6,   13,    4,   15, NULL, NULL, NULL, NULL, NULL, NULL),
    ('E96',  'NX2',    1,    4,   11,    3,   10, NULL, NULL, NULL, NULL, NULL, NULL),
    ('E97',  'NX2',    4,    4,   10,    4,   11, NULL, NULL, NULL, NULL, NULL, NULL),
    ('E99',  'NX2',    3,    6,   10,    4,   17, NULL, NULL, NULL, NULL, NULL, NULL);

CREATE TEMP VIEW _nx2_observed AS
-- Turbo Remix's early Single is the same chart as its later Hard.
-- Later revisions of the same slot are separate only where a pattern change is documented.
SELECT x.code, x.versionKey,
       CASE
           WHEN x.code = 'DB53' AND x.key = 'R' THEN 'H'
           WHEN x.code = 'A18' AND x.key = 'FS' AND x.versionKey IN ('Zero', 'NX', 'NX2') THEN 'FS2'
           WHEN x.code = 'DB53' AND x.key = 'C' AND x.versionKey = 'Zero' THEN 'C2'
           WHEN x.code = 'DB53' AND x.key = 'C' AND x.versionKey IN ('NX', 'NX2') THEN 'C3'
           WHEN x.code = 'D07' AND x.key = 'NM' AND x.versionKey = 'NX2' THEN 'NM2'
           ELSE x.key
       END AS slot,
       CASE WHEN x.level = '??' THEN '??' ELSE printf('%02d', CAST(x.level AS INTEGER)) END AS difficultyTitle
FROM (
    SELECT *, CASE key
        WHEN 'N' THEN normal WHEN 'H' THEN hard WHEN 'C' THEN crazy
        WHEN 'FS' THEN freestyle WHEN 'NM' THEN nightmare
        WHEN 'AN' THEN anotherNormal WHEN 'AH' THEN anotherHard WHEN 'AC' THEN anotherCrazy
        WHEN 'AF' THEN anotherFreestyle WHEN 'AM' THEN anotherNightmare
        WHEN 'D' THEN oldDouble WHEN 'R' THEN remix WHEN 'RD' THEN remixDouble
        WHEN 'C2' THEN revisedCrazy
    END AS level
    FROM _nx2_snapshot CROSS JOIN _nx2_slot
) x
WHERE x.level IS NOT NULL;

CREATE TEMP TABLE _nx2_chart_event AS
WITH states AS (
    SELECT t.code, c.versionId, c.position,
           (SELECT h.operationTitle FROM _nx2_history h JOIN _nx2_version v ON v.key = h.versionKey
            WHERE h.code = t.code AND v.position <= c.position ORDER BY v.position DESC LIMIT 1) AS operationTitle,
           (SELECT s.versionKey FROM _nx2_snapshot s JOIN _nx2_version v ON v.key = s.versionKey
            WHERE s.code = t.code AND v.position <= c.position ORDER BY v.position DESC LIMIT 1) AS snapshot
    FROM _nx2_track t CROSS JOIN _nx2_chain c
), observed AS (
    SELECT s.code, s.versionId, s.position, k.key AS slot, o.difficultyTitle
    FROM states s CROSS JOIN _nx2_slot k
    LEFT JOIN _nx2_observed o ON o.code = s.code AND o.versionKey = s.snapshot AND o.slot = k.key
                             AND s.operationTitle IN ('INSERT','REVIVE')
), transitions AS (
    SELECT *,
           lag(difficultyTitle) OVER (PARTITION BY code,slot ORDER BY position) AS previous,
           count(difficultyTitle) OVER (PARTITION BY code,slot ORDER BY position
                                       ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) AS seen
    FROM observed
)
SELECT code,slot,versionId,
       CASE WHEN difficultyTitle IS NULL THEN 'DELETE'
            WHEN previous IS NULL THEN CASE WHEN seen = 0 THEN 'INSERT' ELSE 'REVIVE' END END AS operationTitle,
       difficultyTitle
FROM transitions WHERE difficultyTitle IS NOT previous;

-- New Another charts on songs already in the database.
WITH events(code, slot, versionKey, operationTitle, difficultyTitle) AS (
    VALUES ('D11', 'AF', 'NX',  'INSERT', '14'),
           ('D11', 'AF', 'NX2', NULL,     '13'),
           ('D11', 'AF', 'NXA', 'DELETE', NULL),
           ('D12', 'AF', 'NX2', 'INSERT', '06'),
           ('D12', 'AF', 'NXA', 'DELETE', NULL)
)
INSERT INTO _nx2_chart_event (code, slot, versionId, operationTitle, difficultyTitle)
SELECT e.code, e.slot, v.versionId, e.operationTitle, e.difficultyTitle
FROM events e JOIN _nx2_version v ON v.key = e.versionKey;

CREATE TEMP VIEW _nx2_chart_keys AS
SELECT e.code,e.slot,e.versionId,k.modeTitle,k.labelTitle,k.another
FROM _nx2_chart_event e JOIN _nx2_slot k ON k.key = e.slot WHERE e.operationTitle = 'INSERT';

CREATE TEMP TABLE _nx2_unlock(
    code TEXT NOT NULL, slot TEXT NOT NULL, versionKey TEXT NOT NULL, description TEXT NOT NULL,
    PRIMARY KEY (code, slot, versionKey)
);
INSERT INTO _nx2_unlock VALUES
    ('A18', 'AC', 'NX',  'Unlock condition: Clear [E-13 Prague] in World Tour.'),
    ('A18', 'AM', 'NX',  'Unlock condition: Clear [E-13 Prague] in World Tour.'),
    ('D07', 'AF', 'NX',  'Unlock condition: Clear [S-02 Buenos Aires] in World Tour.'),
    ('D11', 'AF', 'NX',  'Unlock condition: Clear [A-02 Hanoi] in World Tour.'),
    ('D33', 'H',  'NX',  'Unlock condition: Clear [A-05 Beijing] in World Tour.'),
    ('D33', 'C',  'NX',  'Unlock condition: Clear [A-05 Beijing] in World Tour.'),
    ('D33', 'NM', 'NX',  'Unlock condition: Clear [A-05 Beijing] in World Tour.'),
    ('D38', 'H',  'NX',  'Unlock condition: Clear [A-09 Jakarta] in World Tour.'),
    ('D38', 'C',  'NX',  'Unlock condition: Clear [A-09 Jakarta] in World Tour.'),
    ('D38', 'FS', 'NX',  'Unlock condition: Clear [A-09 Jakarta] in World Tour.'),
    ('D38', 'NM', 'NX',  'Unlock condition: Clear [A-09 Jakarta] in World Tour.'),
    ('D39', 'C',  'NX',  'Unlock condition: Clear [E-14 Ahgoo] in World Tour.'),
    ('D39', 'NM', 'NX',  'Unlock condition: Clear [E-14 Ahgoo] in World Tour.'),
    ('D40', 'H',  'NX',  'Unlock condition: Clear [N-09 Havana] in World Tour.'),
    ('D40', 'FS', 'NX',  'Unlock condition: Clear [N-09 Havana] in World Tour.'),
    ('D43', 'H',  'NX',  'Unlock condition: Clear [S-12 George Town] in World Tour.'),
    ('D43', 'C',  'NX',  'Unlock condition: Clear [S-12 George Town] in World Tour.'),
    ('D43', 'FS', 'NX',  'Unlock condition: Clear [S-12 George Town] in World Tour.'),
    ('D43', 'NM', 'NX',  'Unlock condition: Clear [S-12 George Town] in World Tour.'),
    ('D13', 'AC', 'NX2', 'Unlock condition: Time unlock.'),
    ('D13', 'AM', 'NX2', 'Unlock condition: Time unlock.'),
    ('D21', 'AN', 'NX2', 'Unlock condition: Reach 32% in World Max.'),
    ('D21', 'AH', 'NX2', 'Unlock condition: Clear [Factory] in Morigin.'),
    ('D21', 'AC', 'NX2', 'Unlock condition: Clear [Factory] in Morigin.'),
    ('D21', 'AF', 'NX2', 'Unlock condition: Clear [Factory] in Morigin.'),
    ('D21', 'AM', 'NX2', 'Unlock condition: Enter 55755595 at the Mystery Box in Morigin.'),
    ('D29', 'AH', 'NX2', 'Unlock condition: Clear [Non-Powerful 6] in Harena.'),
    ('D29', 'AC', 'NX2', 'Unlock condition: Clear [* Ehwa] in Mirtain.'),
    ('D29', 'AF', 'NX2', 'Unlock condition: Reach 5% in World Max.'),
    ('D29', 'AM', 'NX2', 'Unlock condition: Clear [??? (May Remix)] in Prue Ocean.'),
    ('E51', 'H',  'NX2', 'Unlock condition: Time unlock.'),
    ('E51', 'FS', 'NX2', 'Unlock condition: Time unlock.'),
    ('E53', 'N',  'NX2', 'Unlock condition: Exceed 10% in World Max.'),
    ('E53', 'H',  'NX2', 'Unlock condition: Exceed 14% in World Max.'),
    ('E53', 'C',  'NX2', 'Unlock condition: Exceed 46% in World Max.'),
    ('E53', 'FS', 'NX2', 'Unlock condition: Exceed 18% in World Max.'),
    ('E53', 'NM', 'NX2', 'Unlock condition: Clear [KTP200] in Cryomiston.'),
    ('E58', 'C',  'NX2', 'Unlock condition: Time unlock.'),
    ('E58', 'NM', 'NX2', 'Unlock condition: Time unlock.'),
    ('E59', 'H',  'NX2', 'Unlock condition: Clear [Mir] in Mirtain.'),
    ('E59', 'C',  'NX2', 'Unlock condition: Clear [Mir] in Mirtain.'),
    ('E59', 'NM', 'NX2', 'Unlock condition: Clear [Mir] in Mirtain.'),
    ('E70', 'H',  'NX2', 'Unlock condition: Clear [*msgoon] in Rootinia.'),
    ('E70', 'C',  'NX2', 'Unlock condition: Clear [*Ahgoo] in Barharn.'),
    ('E70', 'NM', 'NX2', 'Unlock condition: Clear [*CH24] in Shantomia.'),
    ('E71', 'H',  'NX2', 'Unlock condition: Time unlock.'),
    ('E71', 'C',  'NX2', 'Unlock condition: Time unlock.'),
    ('E73', 'C',  'NX2', 'Unlock condition: Reach 60% in World Max.');

CREATE TEMP VIEW _nx2_chart_tags AS
SELECT code,slot,versionId,labelTitle,'INSERT' AS operationTitle
FROM _nx2_chart_keys
WHERE labelTitle IS NOT NULL AND NOT (code = 'DB53' AND slot = 'H')
UNION ALL
SELECT k.code, k.slot, v.versionId, k.labelTitle, 'INSERT'
FROM _nx2_chart_keys k JOIN _nx2_version v ON v.key = 'Exceed 2'
WHERE k.code = 'DB53' AND k.slot = 'H'
UNION ALL
SELECT code,slot,versionId,'ANOTHER','INSERT' FROM _nx2_chart_keys WHERE another
UNION ALL
SELECT k.code,k.slot,v.versionId,'CHINA EXCLUSIVE',
       CASE v.key WHEN 'NX2' THEN 'INSERT' ELSE 'DELETE' END
FROM _nx2_chart_keys k CROSS JOIN _nx2_version v
WHERE k.code IN ('E92','E93','E94','E95','E96','E97','E99') AND v.key IN ('NX2','NXA')
UNION ALL
SELECT k.code,k.slot,v.versionId,'UNLOCK REQUIRED',
       CASE WHEN v.key = u.versionKey THEN 'INSERT' ELSE 'DELETE' END
FROM _nx2_chart_keys k JOIN _nx2_unlock u USING (code,slot) CROSS JOIN _nx2_version v
WHERE v.key IN (u.versionKey, CASE u.versionKey WHEN 'NX' THEN 'NX2' ELSE 'NXA' END);

CREATE TEMP VIEW _nx2_credits AS
SELECT t.code, j.value AS title, j.key AS creditOrder,
       CASE WHEN j.key = 0 THEN '' WHEN j.key = 1 AND json_array_length(t.artists) = 3
            THEN '/' ELSE '&' END AS prefix
FROM _nx2_track t, json_each(t.artists) j;

CREATE TEMP TABLE _nx2_song_ids AS
SELECT t.*,c.cutId,cat.categoryId,v.versionId AS debutVersionId,
       (SELECT max(songId) FROM song) + row_number() OVER (ORDER BY t.code) AS songId
FROM _nx2_track t
LEFT JOIN cut c ON c.internalTitle = t.cutTitle
LEFT JOIN category cat ON cat.internalTitle = t.categoryTitle
LEFT JOIN _nx2_version v ON v.key = t.debut;

INSERT INTO artist (artistId,internalTitle)
SELECT (SELECT max(artistId) FROM artist) + row_number() OVER (ORDER BY x.title),x.title
FROM (SELECT DISTINCT title FROM _nx2_credits) x
WHERE NOT EXISTS (SELECT 1 FROM artist WHERE lower(internalTitle) = lower(x.title));

INSERT INTO label (labelId,internalTitle,sortOrder,description)
SELECT (SELECT max(labelId) + 1 FROM label),'CHINA EXCLUSIVE',
       (SELECT sortOrder + 1 FROM label WHERE internalTitle = 'KOREA EXCLUSIVE'),''
WHERE NOT EXISTS (SELECT 1 FROM label WHERE internalTitle = 'CHINA EXCLUSIVE');

INSERT INTO song (songId,cutId,internalTitle)
SELECT songId,cutId,title FROM _nx2_song_ids;

INSERT INTO songArtist (songId,artistId,sortOrder,prefix)
SELECT t.songId,a.artistId,c.creditOrder,c.prefix
FROM _nx2_song_ids t JOIN _nx2_credits c USING (code)
LEFT JOIN artist a ON lower(a.internalTitle) = lower(c.title);

INSERT INTO songGameIdentifier (songGameIdentifierId,songId,gameIdentifier)
SELECT (SELECT max(songGameIdentifierId) FROM songGameIdentifier) + row_number() OVER (ORDER BY code),songId,code
FROM _nx2_song_ids;

INSERT INTO songGameIdentifier (songGameIdentifierId, songId, gameIdentifier)
SELECT (SELECT max(songGameIdentifierId) FROM songGameIdentifier)
       + row_number() OVER (ORDER BY e.gameIdentifier), t.songId, e.gameIdentifier
FROM _nx2_song_ids t
JOIN (SELECT DISTINCT code, gameIdentifier FROM _nx2_code_event WHERE code <> gameIdentifier) e USING (code);

INSERT INTO songGameIdentifierVersion (songGameIdentifierId,versionId,operationId,internalDescription)
SELECT g.songGameIdentifierId,t.debutVersionId,o.operationId,NULL
FROM _nx2_song_ids t JOIN songGameIdentifier g ON g.songId = t.songId AND g.gameIdentifier = t.code
JOIN operation o ON o.internalTitle = 'INSERT'
WHERE NOT EXISTS (SELECT 1 FROM _nx2_code_event e WHERE e.code = t.code)
UNION ALL
SELECT g.songGameIdentifierId, v.versionId, o.operationId, NULL
FROM _nx2_code_event e JOIN _nx2_song_ids t USING (code)
JOIN songGameIdentifier g ON g.songId = t.songId AND g.gameIdentifier = e.gameIdentifier
JOIN _nx2_version v ON v.key = e.versionKey
JOIN operation o ON o.internalTitle = e.operationTitle;

INSERT INTO songCategory (songCategoryId,songId,categoryId)
SELECT (SELECT max(songCategoryId) FROM songCategory) + row_number() OVER (ORDER BY code),songId,categoryId
FROM _nx2_song_ids;

INSERT INTO songCategoryVersion (songCategoryId,songId,versionId)
SELECT sc.songCategoryId,t.songId,t.debutVersionId FROM _nx2_song_ids t JOIN songCategory sc USING (songId);

CREATE TEMP VIEW _nx2_bpm (songId, versionKey, bpmMin, bpmMax) AS
SELECT songId, debut, CASE code WHEN 'D10' THEN 100 WHEN 'D33' THEN 128 ELSE bpm END, bpm
FROM _nx2_song_ids
UNION ALL
SELECT songId, 'NX2', 126, bpm FROM _nx2_song_ids WHERE code = 'D33';

INSERT INTO songBpm (songBpmId,songId,bpmMin,bpmMax)
SELECT (SELECT max(songBpmId) FROM songBpm) + row_number() OVER (ORDER BY songId,bpmMin),songId,bpmMin,bpmMax
FROM _nx2_bpm;

INSERT INTO songBpmVersion (songBpmId,songId,versionId)
SELECT sb.songBpmId,b.songId,v.versionId
FROM _nx2_bpm b
JOIN songBpm sb ON sb.songId = b.songId AND sb.bpmMin = b.bpmMin AND sb.bpmMax = b.bpmMax
JOIN _nx2_version v ON v.key = b.versionKey;

INSERT INTO songTitle (songTitleId,songId,languageId,title)
SELECT (SELECT max(songTitleId) FROM songTitle) + row_number() OVER (ORDER BY t.code,st.languageTitle),
       t.songId,l.languageId,st.title
FROM _nx2_song_ids t JOIN _nx2_title st USING (code)
LEFT JOIN language l ON l.internalTitle = st.languageTitle;

INSERT INTO songTitleVersion (songTitleId,songId,languageId,versionId)
SELECT st.songTitleId,t.songId,st.languageId,t.debutVersionId
FROM _nx2_song_ids t JOIN songTitle st USING (songId);

INSERT INTO songCard (songCardId,songId,path,sortOrder)
SELECT (SELECT max(songCardId) FROM songCard) + row_number() OVER (ORDER BY code),
       songId,'/img/card/' || code || '.png',0 FROM _nx2_song_ids;

INSERT INTO songCardVersion (songCardId,versionId,operationId,internalDescription)
SELECT c.songCardId,t.debutVersionId,o.operationId,NULL
FROM _nx2_song_ids t JOIN songCard c USING (songId) JOIN operation o ON o.internalTitle = 'INSERT';

INSERT INTO songVersion (songId,versionId,operationId,internalDescription)
SELECT t.songId,v.versionId,o.operationId,h.description
FROM _nx2_song_ids t JOIN _nx2_history h USING (code)
LEFT JOIN _nx2_version v ON v.key = h.versionKey
LEFT JOIN operation o ON o.internalTitle = h.operationTitle;

CREATE TEMP TABLE _nx2_chart_ids AS
SELECT k.code,k.slot,k.modeTitle,g.songId,
       (SELECT max(chartId) FROM chart) + row_number() OVER (ORDER BY k.code,k.slot) AS chartId
FROM _nx2_chart_keys k LEFT JOIN songGameIdentifier g ON g.gameIdentifier = k.code;

INSERT INTO chart (chartId,songId)
SELECT chartId,songId FROM _nx2_chart_ids;

WITH credits(code, stepmakerTitle, slots) AS (
    VALUES
        ('A18',  'EHNE',               '["AC","AM"]'),
        ('C08',  'JKD',                '["FS"]'),
        ('C11',  'JKD',                '["C","NM","AM"]'),
        ('C17',  'JKD',                '["H"]'),
        ('D04',  'JKD',                '["N","FS"]'),
        ('D04',  'EHNE',               '["H","C","NM"]'),
        ('D07',  'EHNE',               '["H","C","NM","NM2"]'),
        ('D07',  'JKD',                '["FS"]'),
        ('D08',  'Rune',               '["N","H","C","NM"]'),
        ('D08',  'EHNE',               '["FS"]'),
        ('D09',  'Overdeath',          '["N"]'),
        ('D09',  'JKD',                '["H","FS"]'),
        ('D09',  'WING',               '["C"]'),
        ('D09',  'EHNE',               '["NM"]'),
        ('D10',  'BlueEyes/Headcanon', '["N"]'),
        ('D10',  'AHGOO',              '["H","FS"]'),
        ('D10',  'EHNE',               '["C","NM"]'),
        ('D13',  'JKD',                '["N","H","C","FS","NM","C2"]'),
        ('D19',  'Rune',               '["H"]'),
        ('D19',  'EHNE',               '["C","FS"]'),
        ('D19',  'MSGOON',             '["NM"]'),
        ('D20',  'WING',               '["N","H","C","FS","NM"]'),
        ('D21',  'JKD',                '["N","H","C","FS","NM"]'),
        ('D21',  'EHNE',               '["AN","AH","AC","AF","AM"]'),
        ('D22',  'WING',               '["N","H","C","FS"]'),
        ('D22',  'EHNE',               '["NM"]'),
        ('D29',  'EHNE',               '["AH","AC","AM"]'),
        ('DC42', 'AHGOO',              '["C"]'),
        -- Explicit ANDAMIRO credits from the source descriptions.
        ('902',  'ANDAMIRO',           '["AM"]'),
        ('A15',  'ANDAMIRO',           '["C","NM"]'),
        ('A17',  'ANDAMIRO',           '["C","NM"]'),
        ('A18',  'ANDAMIRO',           '["C","NM","FS2"]'),
        ('A20',  'ANDAMIRO',           '["C","NM"]'),
        ('B20',  'ANDAMIRO',           '["C","NM"]'),
        ('C08',  'ANDAMIRO',           '["N","H","C","NM"]'),
        ('C10',  'ANDAMIRO',           '["N","H","FS"]'),
        ('C11',  'ANDAMIRO',           '["H","FS"]'),
        ('C12',  'ANDAMIRO',           '["C","NM"]'),
        ('C16',  'ANDAMIRO',           '["H","C","FS","NM"]'),
        ('C17',  'ANDAMIRO',           '["N","C","FS","NM"]'),
        ('C20',  'ANDAMIRO',           '["N","H","C","FS","NM"]'),
        ('D07',  'ANDAMIRO',           '["N","AF"]'),
        ('D08',  'ANDAMIRO',           '["AF"]'),
        ('D11',  'ANDAMIRO',           '["AF"]'),
        ('D12',  'ANDAMIRO',           '["AF"]'),
        ('D13',  'ANDAMIRO',           '["AC","AM"]'),
        ('D19',  'ANDAMIRO',           '["N"]'),
        ('D29',  'ANDAMIRO',           '["AF"]'),
        ('D33',  'ANDAMIRO',           '["H","C","NM"]'),
        ('D38',  'ANDAMIRO',           '["H","C","FS","NM"]'),
        ('D39',  'ANDAMIRO',           '["C","NM"]'),
        ('D40',  'ANDAMIRO',           '["H","FS"]'),
        ('D43',  'ANDAMIRO',           '["H","C","FS","NM"]'),
        ('DB53', 'ANDAMIRO',           '["H","C2","C3"]'),
        ('DC42', 'ANDAMIRO',           '["H","FS"]'),
        ('E56',  'ANDAMIRO',           '["H"]'),
        ('E58',  'ANDAMIRO',           '["H","C","NM"]'),
        ('E59',  'ANDAMIRO',           '["H","C","NM"]'),
        ('E70',  'ANDAMIRO',           '["H","C","NM"]'),
        ('E71',  'ANDAMIRO',           '["H","C"]'),
        ('E73',  'ANDAMIRO',           '["C"]'),
        -- Use ANDAMIRO as the fallback where no source credits the chart.
        ('902',  'ANDAMIRO',           '["N","H","C","FS","D"]'),
        ('A15',  'ANDAMIRO',           '["N","H","FS"]'),
        ('A17',  'ANDAMIRO',           '["N","H","FS"]'),
        ('A18',  'ANDAMIRO',           '["N","H","FS"]'),
        ('A20',  'ANDAMIRO',           '["N","H","FS"]'),
        ('A21',  'ANDAMIRO',           '["N","H","C","FS","NM"]'),
        ('A23',  'ANDAMIRO',           '["N","H","C","FS","NM"]'),
        ('B03',  'ANDAMIRO',           '["N","H","C","FS","NM"]'),
        ('B09',  'ANDAMIRO',           '["N","H","C","FS","NM"]'),
        ('B20',  'ANDAMIRO',           '["N","H","FS"]'),
        ('C12',  'ANDAMIRO',           '["N","H","FS"]'),
        ('DB30', 'ANDAMIRO',           '["H","C","FS"]'),
        ('DB53', 'ANDAMIRO',           '["C","FS","RD"]'),
        ('DB55', 'ANDAMIRO',           '["H","C","FS","R","RD"]'),
        ('E92',  'ANDAMIRO',           '["N","H","C","FS","NM"]'),
        ('E93',  'ANDAMIRO',           '["N","H","C","FS","NM"]'),
        ('E94',  'ANDAMIRO',           '["N","H","C","FS","NM"]'),
        ('E95',  'ANDAMIRO',           '["N","H","C","FS","NM"]'),
        ('E96',  'ANDAMIRO',           '["N","H","C","FS","NM"]'),
        ('E97',  'ANDAMIRO',           '["N","H","C","FS","NM"]'),
        ('E99',  'ANDAMIRO',           '["N","H","C","FS","NM"]')
)
INSERT OR ROLLBACK INTO chartStepmaker (chartId, stepmakerId, sortOrder, prefix)
SELECT c.chartId, s.stepmakerId, 0, ''
FROM credits x
CROSS JOIN json_each(x.slots) j
LEFT JOIN _nx2_chart_ids c ON c.code = x.code AND c.slot = j.value
LEFT JOIN stepmaker s ON s.internalTitle = x.stepmakerTitle;

INSERT INTO chartVersion (chartId,versionId,operationId,internalDescription)
SELECT c.chartId,e.versionId,o.operationId,u.description
FROM _nx2_chart_ids c JOIN _nx2_chart_event e USING (code,slot)
JOIN _nx2_version v USING (versionId)
LEFT JOIN _nx2_unlock u ON u.code = e.code AND u.slot = e.slot AND u.versionKey = v.key
LEFT JOIN operation o ON o.internalTitle = e.operationTitle
WHERE e.operationTitle IS NOT NULL;

-- Clear the NX World Tour text along with its unlock label in NX2.
-- A chart that already has an NX2 event gets its description from that event.
INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, v.versionId, o.operationId, NULL
FROM _nx2_chart_ids c JOIN _nx2_unlock u USING (code, slot)
JOIN _nx2_version v ON v.key = 'NX2'
JOIN operation o ON o.internalTitle = 'EXISTS'
WHERE u.versionKey = 'NX'
  AND NOT EXISTS (
      SELECT 1 FROM chartVersion e WHERE e.chartId = c.chartId AND e.versionId = v.versionId
  )
  AND u.description = (
      SELECT CASE WHEN op.internalTitle <> 'DELETE' THEN e.internalDescription END
      FROM chartVersion e JOIN _nx2_chain p USING (versionId) JOIN operation op USING (operationId)
      WHERE e.chartId = c.chartId AND p.position < v.position
      ORDER BY p.position DESC LIMIT 1
  );

INSERT INTO chartRating (chartRatingId,chartId,modeId,difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating) + row_number() OVER (ORDER BY x.chartId,x.difficultyTitle),
       x.chartId,m.modeId,d.difficultyId
FROM (
    SELECT DISTINCT c.chartId,c.modeTitle,e.difficultyTitle FROM _nx2_chart_ids c JOIN _nx2_chart_event e USING (code,slot)
    WHERE e.difficultyTitle IS NOT NULL
) x LEFT JOIN mode m ON m.internalTitle = x.modeTitle LEFT JOIN difficulty d ON d.internalTitle = x.difficultyTitle;

INSERT INTO chartRatingVersion (chartRatingId,chartId,versionId)
SELECT r.chartRatingId,c.chartId,e.versionId
FROM _nx2_chart_ids c JOIN _nx2_chart_event e USING (code,slot)
JOIN mode m ON m.internalTitle = c.modeTitle JOIN difficulty d ON d.internalTitle = e.difficultyTitle
JOIN chartRating r ON r.chartId = c.chartId AND r.modeId = m.modeId AND r.difficultyId = d.difficultyId;

INSERT INTO chartLabel (chartLabelId,chartId,labelId)
SELECT (SELECT max(chartLabelId) FROM chartLabel) + row_number() OVER (ORDER BY x.chartId,x.labelTitle),
       x.chartId,l.labelId
FROM (
    SELECT DISTINCT c.chartId,t.labelTitle FROM _nx2_chart_ids c JOIN _nx2_chart_tags t USING (code,slot)
) x LEFT JOIN label l ON l.internalTitle = x.labelTitle;

INSERT INTO chartLabelVersion (chartLabelId,versionId,operationId,internalDescription)
SELECT cl.chartLabelId,t.versionId,o.operationId,NULL
FROM _nx2_chart_ids c JOIN _nx2_chart_tags t USING (code,slot)
JOIN label l ON l.internalTitle = t.labelTitle
JOIN chartLabel cl ON cl.labelId = l.labelId AND cl.chartId = c.chartId
LEFT JOIN operation o ON o.internalTitle = t.operationTitle;

-- Existing charts: add only the NX2 events, ratings or mode labels that are missing.
-- E51/E53 retain their Infinity events and ratings as a separate version branch.
CREATE TEMP TABLE _nx2_existing(
    code TEXT NOT NULL, slot TEXT NOT NULL, chartId INTEGER NOT NULL UNIQUE,
    modeId INTEGER NOT NULL, difficultyTitle TEXT NOT NULL, labelTitle TEXT NOT NULL,
    addEvent INTEGER NOT NULL, addRating INTEGER NOT NULL, addLabel INTEGER NOT NULL,
    PRIMARY KEY(code,slot)
);
WITH fixes(code, slot, difficultyTitle, addEvent, addRating, addLabel) AS (
    VALUES
        ('212', 'H',  '06', 0, 1, 0),
        ('B13', 'N',  '03', 0, 1, 1),
        ('B13', 'H',  '07', 0, 1, 1),
        ('B13', 'C',  '16', 0, 0, 1),
        ('B13', 'FS', '07', 0, 1, 1),
        ('B13', 'NM', '18', 0, 1, 1),
        ('D12', 'N',  '03', 0, 0, 1),
        ('D12', 'H',  '05', 0, 0, 1),
        ('D12', 'C',  '13', 0, 0, 1),
        ('D12', 'FS', '07', 0, 0, 1),
        ('D12', 'NM', '13', 0, 0, 1),
        ('E51', 'H',  '08', 1, 1, 1),
        ('E51', 'FS', '09', 1, 1, 1),
        ('E53', 'N',  '05', 1, 1, 1),
        ('E53', 'H',  '09', 1, 1, 1),
        ('E53', 'C',  '17', 1, 1, 1),
        ('E53', 'FS', '07', 1, 1, 1),
        ('E53', 'NM', '19', 1, 1, 1),
        ('303', 'AC', '18', 0, 1, 0),
        ('E24', 'AH', '16', 0, 1, 0)
), matches AS (
    SELECT f.*,c.chartId,r.modeId,k.labelTitle
    FROM fixes f JOIN _nx2_slot k ON k.key = f.slot
    JOIN songGameIdentifier g ON g.gameIdentifier = f.code
    JOIN chart c USING (songId) JOIN chartRating r USING (chartId)
    JOIN mode m ON m.modeId = r.modeId AND m.internalTitle = k.modeTitle
    JOIN difficulty d ON d.difficultyId = r.difficultyId AND d.internalTitle =
        CASE WHEN f.code = 'E53' THEN
            CASE f.slot WHEN 'H' THEN '08' WHEN 'C' THEN '16' WHEN 'FS' THEN '09' WHEN 'NM' THEN '17' ELSE '05' END
        ELSE f.difficultyTitle END
    WHERE EXISTS (
        SELECT 1 FROM chartLabel cl JOIN label l USING (labelId)
        WHERE cl.chartId = c.chartId AND l.internalTitle = k.labelTitle
    ) OR f.code = 'D12'
)
INSERT OR ROLLBACK INTO _nx2_existing
SELECT f.code,f.slot,m.chartId,m.modeId,f.difficultyTitle,m.labelTitle,f.addEvent,f.addRating,f.addLabel
FROM fixes f LEFT JOIN matches m USING (code,slot);

INSERT INTO chartVersion (chartId,versionId,operationId,internalDescription)
SELECT e.chartId,v.versionId,o.operationId,u.description
FROM _nx2_existing e JOIN _nx2_version v ON v.key = 'NX2'
JOIN operation o ON o.internalTitle = 'INSERT'
LEFT JOIN _nx2_unlock u ON u.code = e.code AND u.slot = e.slot AND u.versionKey = v.key
WHERE e.addEvent;

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT e.chartId, v.versionId, o.operationId, NULL
FROM _nx2_existing e JOIN _nx2_version v ON v.key = 'NXA'
JOIN operation o ON o.internalTitle = 'DELETE'
WHERE e.addEvent AND e.code IN ('E51', 'E53');

INSERT INTO chartRating (chartRatingId,chartId,modeId,difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating) + row_number() OVER (ORDER BY e.chartId),
       e.chartId,e.modeId,d.difficultyId
FROM _nx2_existing e JOIN difficulty d ON d.internalTitle = e.difficultyTitle
WHERE e.addRating AND NOT EXISTS (
    SELECT 1 FROM chartRating r WHERE r.chartId = e.chartId AND r.modeId = e.modeId AND r.difficultyId = d.difficultyId
);

INSERT INTO chartRatingVersion (chartRatingId,chartId,versionId)
SELECT r.chartRatingId,e.chartId,v.versionId
FROM _nx2_existing e JOIN _nx2_version v ON v.key = 'NX2'
JOIN difficulty d ON d.internalTitle = e.difficultyTitle
JOIN chartRating r ON r.chartId = e.chartId AND r.modeId = e.modeId AND r.difficultyId = d.difficultyId
WHERE e.addRating;

CREATE TEMP VIEW _nx2_existing_tags AS
SELECT code,chartId,labelTitle FROM _nx2_existing WHERE addLabel
UNION ALL
SELECT e.code,e.chartId,'UNLOCK REQUIRED'
FROM _nx2_existing e JOIN _nx2_unlock u USING (code,slot)
WHERE u.versionKey = 'NX2';

INSERT INTO chartLabel (chartLabelId,chartId,labelId)
SELECT (SELECT max(chartLabelId) FROM chartLabel) + row_number() OVER (ORDER BY t.chartId,t.labelTitle),
       t.chartId,l.labelId
FROM _nx2_existing_tags t JOIN label l ON l.internalTitle = t.labelTitle
WHERE NOT EXISTS (SELECT 1 FROM chartLabel cl WHERE cl.chartId = t.chartId AND cl.labelId = l.labelId);

INSERT INTO chartLabelVersion (chartLabelId,versionId,operationId,internalDescription)
SELECT cl.chartLabelId,v.versionId,o.operationId,NULL
FROM _nx2_existing_tags t JOIN label l ON l.internalTitle = t.labelTitle
JOIN chartLabel cl ON cl.chartId = t.chartId AND cl.labelId = l.labelId
CROSS JOIN _nx2_version v
JOIN operation o ON o.internalTitle = CASE v.key WHEN 'NX2' THEN 'INSERT' ELSE 'DELETE' END
WHERE v.key = 'NX2' OR (v.key = 'NXA' AND t.code IN ('D12','E51','E53'));

-- Clear inherited NX unlock text on existing charts whose unlock label ends in NX2.
WITH expired AS (
    SELECT DISTINCT cl.chartId, dst.versionId, old.internalDescription AS description
    FROM _nx2_version dst
    JOIN chartLabelVersion lv ON lv.versionId = dst.versionId
    JOIN operation removed ON removed.operationId = lv.operationId AND removed.internalTitle = 'DELETE'
    JOIN chartLabel cl USING (chartLabelId)
    JOIN label l ON l.labelId = cl.labelId AND l.internalTitle = 'UNLOCK REQUIRED'
    JOIN chart c USING (chartId)
    JOIN chartVersion old ON old.chartId = cl.chartId AND old.versionId = (
        SELECT p.versionId
        FROM chartVersion cv JOIN _nx2_chain p USING (versionId)
        WHERE cv.chartId = cl.chartId AND p.position < dst.position
        ORDER BY p.position DESC LIMIT 1
    )
    JOIN _nx2_version src ON src.key = 'NX' AND src.versionId = old.versionId
    JOIN operation active ON active.operationId = old.operationId AND active.internalTitle <> 'DELETE'
    WHERE dst.key = 'NX2'
      AND (
          SELECT o.internalTitle
          FROM songVersion sv JOIN _nx2_chain p USING (versionId) JOIN operation o USING (operationId)
          WHERE sv.songId = c.songId AND p.position <= dst.position
          ORDER BY p.position DESC LIMIT 1
      ) <> 'DELETE'
      AND NOT EXISTS (
          SELECT 1 FROM chartVersion cv WHERE cv.chartId = cl.chartId AND cv.versionId = dst.versionId
      )
)
INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT e.chartId, e.versionId, o.operationId,
       CASE WHEN e.description = 'Unlock condition: pass Bern in Europe. While first half is new, ending is based off Division chart Wild version.'
            THEN 'While first half is new, ending is based off Division chart Wild version.' END
FROM expired e JOIN operation o ON o.internalTitle = 'EXISTS'
WHERE e.description LIKE 'Unlock condition:%' OR e.description = 'To unlock, play 2-1 in Arcade 200 times.';

DROP VIEW _nx2_existing_tags;
DROP TABLE _nx2_existing;
DROP TABLE _nx2_chart_ids;
DROP VIEW _nx2_bpm;
DROP TABLE _nx2_song_ids;
DROP VIEW _nx2_credits;
DROP VIEW _nx2_chart_tags;
DROP TABLE _nx2_unlock;
DROP VIEW _nx2_chart_keys;
DROP TABLE _nx2_chart_event;
DROP VIEW _nx2_observed;
DROP TABLE _nx2_snapshot;
DROP TABLE _nx2_slot;
DROP TABLE _nx2_history;
DROP TABLE _nx2_title;
DROP TABLE _nx2_code_event;
DROP TABLE _nx2_track;
DROP TABLE _nx2_version;
DROP TABLE _nx2_chain;
DROP TABLE _nx2_release;

COMMIT;
