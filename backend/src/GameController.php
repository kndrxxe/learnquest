<?php
declare(strict_types=1);

final class GameController
{
    public static function create(array $user): never
    {
        Auth::requireTeacher($user);
        $body = Http::body();
        $quizId = (string)($body['quiz_id'] ?? '');
        $pdo = Database::connection();
        $q = $pdo->prepare('SELECT id FROM public.quizzes WHERE id = :id AND owner_id = :uid');
        $q->execute(['id' => $quizId, 'uid' => $user['id']]);
        if (!$q->fetch()) Http::json(['error' => 'Quiz not found'], 404);

        $pin = (string) random_int(100000, 999999);
        $stmt = $pdo->prepare("INSERT INTO public.game_sessions (quiz_id, host_id, pin, status) VALUES (:quiz, :host, :pin, 'lobby') RETURNING id, pin, status, created_at");
        $stmt->execute(['quiz' => $quizId, 'host' => $user['id'], 'pin' => $pin]);
        Http::json(['data' => $stmt->fetch()], 201);
    }

    public static function join(array $user): never
    {
        $body = Http::body();
        $pin = preg_replace('/\D/', '', (string)($body['pin'] ?? ''));
        $displayName = trim((string)($body['display_name'] ?? ''));
        if (strlen($pin) !== 6 || $displayName === '' || mb_strlen($displayName) > 50) Http::json(['error' => 'Valid six-digit PIN and display name required'], 422);
        $pdo = Database::connection();
        $find = $pdo->prepare("SELECT id FROM public.game_sessions WHERE pin = :pin AND status = 'lobby' AND created_at > now() - interval '12 hours'");
        $find->execute(['pin' => $pin]);
        $game = $find->fetch();
        if (!$game) Http::json(['error' => 'Game not found or no longer accepting players'], 404);
        $stmt = $pdo->prepare('INSERT INTO public.game_participants (session_id, user_id, display_name) VALUES (:sid, :uid, :name) ON CONFLICT (session_id, user_id) DO UPDATE SET display_name = EXCLUDED.display_name RETURNING id, session_id, display_name');
        $stmt->execute(['sid' => $game['id'], 'uid' => $user['id'], 'name' => $displayName]);
        Http::json(['data' => $stmt->fetch()], 201);
    }

    public static function start(array $user, string $gameId): never
    {
        $pdo = Database::connection();
        $stmt = $pdo->prepare("UPDATE public.game_sessions SET status = 'active', started_at = now() WHERE id = :id AND host_id = :uid AND status = 'lobby' RETURNING id, pin, status, started_at");
        $stmt->execute(['id' => $gameId, 'uid' => $user['id']]);
        $game = $stmt->fetch();
        if (!$game) Http::json(['error' => 'Game not found or cannot be started'], 404);
        Http::json(['data' => $game]);
    }
}
