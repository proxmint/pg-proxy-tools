CREATE EXTENSION proxy_tools;
-- The common formats all read as the same proxy
SELECT DISTINCT p.* FROM unnest(ARRAY['1.2.3.4:8080:bob:s3cret', 'bob:s3cret@1.2.3.4:8080', 'bob:s3cret:1.2.3.4:8080', '1.2.3.4:8080@bob:s3cret', '  1.2.3.4:8080:bob:s3cret  ']) line, parse_proxy(line) p;
SELECT * FROM parse_proxy('SOCKS5://bob:p%40ss@gw.example.com:1080/');
-- No login, an empty login, a URL with only a user, IPv6, a name without a dot
SELECT line, p.* FROM unnest(ARRAY['1.2.3.4:80', '1.2.3.4:80::', 'http://KEY@1.2.3.4:80', '[2001:db8::1]:80:bob:pw', 'http://proxy:3128']) line, parse_proxy(line) p;
-- A password may hold ":" and "@", and a numeric one doesn't flip the order
SELECT line, (parse_proxy(line)).password FROM unnest(ARRAY['1.2.3.4:8080:bob:a:b', 'bob:p@ss@1.2.3.4:8080', '1.2.3.4:8080@bob:p@ss', 'bob:12345:1.2.3.4:8080']) line;
-- In a URL the login comes first
SELECT line, (parse_proxy(line)).host FROM unnest(ARRAY['http://10.0.0.1:99@1.2.3.4:8080', '10.0.0.1:99@1.2.3.4:8080']) line;
-- Not a proxy
SELECT count(*), count(parse_proxy(line)), count(proxy_url(line)) FROM unnest(ARRAY['', ' ', 'hello', '1.2.3.4', '1.2.3.4:99999', '1.2.3.4:0', '1.2.3.4:80:bob', 'nohost:80:bob:pw', 'ftp://1.2.3.4:80', 'http://', ':80', '1..2:80', '[::1]', E'1.2.3.4:80:a:b\n5.6.7.8:80:a:b', NULL]) line;
-- Logins are percent-encoded once, whether or not they came encoded
SELECT proxy_url(line) FROM unnest(ARRAY['1.2.3.4:8080', '[::1]:80', '1.2.3.4:8080:bob:p@ss:w/rd', 'http://bob:p%40ss%3aw%2Frd@1.2.3.4:8080', '1.2.3.4:8080:login__cr.us;sessid.a1:pw', 'http://bob:100%@1.2.3.4:8080']) line;
-- Bytes that aren't text stay encoded
SELECT line, (parse_proxy(line)).password, proxy_url(line) FROM unnest(ARRAY['http://bob:%FFx@1.2.3.4:80', 'http://bob:a%00b@1.2.3.4:80']) line;
-- The second argument fills in a missing scheme and never replaces one
SELECT proxy_url('1.2.3.4:8080', 'SOCKS5'), proxy_url('http://1.2.3.4:8080', 'socks5'), proxy_url('1.2.3.4:8080', NULL);
SELECT proxy_url('1.2.3.4:80', 'ftp');
-- As a generated column
CREATE TABLE proxies (line text, url text GENERATED ALWAYS AS (proxy_url(line)) STORED);
INSERT INTO proxies SELECT 'gw.example.com:80:u' || i || ':a-long-password-' || i FROM generate_series(1, 20000) i;
SELECT count(*) FILTER (WHERE url = 'http://u' || i || ':a-long-password-' || i || '@gw.example.com:80') FROM (SELECT url, substring(line FROM ':u(\d+):') i FROM proxies) t;
