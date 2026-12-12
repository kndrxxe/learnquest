<?php
declare(strict_types=1);

final class Database
{
    private static ?PDO $pdo = null;

    public static function connection(): PDO
    {
        if (self::$pdo instanceof PDO) return self::$pdo;
        $url = getenv('DATABASE_URL') ?: '';
        if ($url === '') throw new RuntimeException('DATABASE_URL is not configured');
        $parts = parse_url($url);
        if (!$parts || empty($parts['host']) || empty($parts['user']) || !isset($parts['pass'])) {
            throw new RuntimeException('DATABASE_URL is invalid');
        }
        $db = ltrim($parts['path'] ?? '/postgres', '/');
        parse_str($parts['query'] ?? '', $query);
        $sslMode = $query['sslmode'] ?? 'require';
        if ($sslMode !== 'require' && $sslMode !== 'verify-full') $sslMode = 'require';
        $dsn = sprintf('pgsql:host=%s;port=%d;dbname=%s;sslmode=%s', $parts['host'], $parts['port'] ?? 5432, $db, $sslMode);
        self::$pdo = new PDO($dsn, rawurldecode($parts['user']), rawurldecode($parts['pass']), [
            PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
            PDO::ATTR_EMULATE_PREPARES => false,
            PDO::ATTR_PERSISTENT => false,
        ]);
        return self::$pdo;
    }
}
