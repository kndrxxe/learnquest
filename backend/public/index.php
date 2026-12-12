<?php
declare(strict_types=1);

require_once dirname(__DIR__) . '/src/bootstrap.php';

try {
    $method = Http::method();
    $path = Http::path();

    if ($method === 'GET' && $path === '/api/health') {
        Database::connection()->query('SELECT 1');
        Http::json(['ok' => true, 'service' => 'learnquest-api']);
    }

    if ($method === 'GET' && $path === '/api/me') {
        $user = Auth::user();
        $stmt = Database::connection()->prepare('SELECT id, display_name, role FROM public.profiles WHERE id = :id');
        $stmt->execute(['id' => $user['id']]);
        Http::json(['data' => $stmt->fetch() ?: ['id' => $user['id'], 'email' => $user['email'] ?? null]]);
    }

    $user = Auth::user();
    if ($method === 'GET' && $path === '/api/quizzes') QuizController::index($user);
    if ($method === 'POST' && $path === '/api/quizzes') QuizController::create($user);
    if ($method === 'POST' && $path === '/api/games') GameController::create($user);
    if ($method === 'POST' && $path === '/api/games/join') GameController::join($user);
    if ($method === 'POST' && preg_match('#^/api/games/([0-9a-f-]+)/start$#i', $path, $m)) {
        Auth::requireTeacher($user);
        GameController::start($user, $m[1]);
    }

    Http::json(['error' => 'Not found'], 404);
} catch (Throwable $e) {
    error_log((getenv('APP_ENV') === 'local' ? (string)$e : $e->getMessage()));
    Http::json(['error' => getenv('APP_DEBUG') === 'true' ? $e->getMessage() : 'Internal server error'], 500);
}
