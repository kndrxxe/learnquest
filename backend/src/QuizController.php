<?php
declare(strict_types=1);

final class QuizController
{
    public static function index(array $user): never
    {
        $stmt = Database::connection()->prepare(
            'SELECT id, title, description, status, created_at FROM public.quizzes WHERE owner_id = :uid ORDER BY created_at DESC LIMIT 100'
        );
        $stmt->execute(['uid' => $user['id']]);
        Http::json(['data' => $stmt->fetchAll()]);
    }

    public static function create(array $user): never
    {
        Auth::requireTeacher($user);
        $body = Http::body();
        $title = trim((string)($body['title'] ?? ''));
        if ($title === '' || mb_strlen($title) > 160) Http::json(['error' => 'Title is required (max 160 characters)'], 422);
        $stmt = Database::connection()->prepare(
            "INSERT INTO public.quizzes (owner_id, title, description, status) VALUES (:uid, :title, :description, 'draft') RETURNING id, title, description, status, created_at"
        );
        $stmt->execute(['uid' => $user['id'], 'title' => $title, 'description' => trim((string)($body['description'] ?? ''))]);
        Http::json(['data' => $stmt->fetch()], 201);
    }
}
