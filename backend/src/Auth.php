<?php
declare(strict_types=1);

final class Auth
{
    public static function user(): array
    {
        $token = Http::bearer();
        if (!$token) Http::json(['error' => 'Authentication required'], 401);
        $base = rtrim(getenv('SUPABASE_URL') ?: '', '/');
        $key = getenv('SUPABASE_PUBLISHABLE_KEY') ?: '';
        if (!$base || !$key) Http::json(['error' => 'Auth service is not configured'], 500);

        $ch = curl_init($base . '/auth/v1/user');
        curl_setopt_array($ch, [
            CURLOPT_RETURNTRANSFER => true,
            CURLOPT_TIMEOUT => 8,
            CURLOPT_HTTPHEADER => ['apikey: ' . $key, 'Authorization: Bearer ' . $token],
        ]);
        $response = curl_exec($ch);
        $status = (int) curl_getinfo($ch, CURLINFO_HTTP_CODE);
        curl_close($ch);
        $user = is_string($response) ? json_decode($response, true) : null;
        if ($status !== 200 || !is_array($user) || empty($user['id'])) {
            Http::json(['error' => 'Invalid or expired access token'], 401);
        }
        return $user;
    }

    public static function requireTeacher(array $user): void
    {
        $stmt = Database::connection()->prepare('SELECT role FROM public.profiles WHERE id = :id');
        $stmt->execute(['id' => $user['id']]);
        $role = $stmt->fetchColumn();
        if ($role !== 'teacher' && $role !== 'admin') Http::json(['error' => 'Teacher access required'], 403);
    }
}
