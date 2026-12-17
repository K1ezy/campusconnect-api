<?php

return [

    /*
    |--------------------------------------------------------------------------
    | Third Party Services
    |--------------------------------------------------------------------------
    |
    | This file is for storing the credentials for third party services such
    | as Resend, Postmark, AWS, and more. This file provides the de facto
    | location for this type of information, allowing packages to have
    | a conventional file to locate the various service credentials.
    |
    */

    'postmark' => [
        'key' => env('POSTMARK_API_KEY'),
    ],

    'resend' => [
        'key' => env('RESEND_API_KEY'),
    ],

    'ses' => [
        'key' => env('AWS_ACCESS_KEY_ID'),
        'secret' => env('AWS_SECRET_ACCESS_KEY'),
        'region' => env('AWS_DEFAULT_REGION', 'us-east-1'),
    ],

    'slack' => [
        'notifications' => [
            'bot_user_oauth_token' => env('SLACK_BOT_USER_OAUTH_TOKEN'),
            'channel' => env('SLACK_BOT_USER_DEFAULT_CHANNEL'),
        ],
    ],

    'ai' => [
        'provider' => env('AI_PROVIDER', 'local'), // github | deepseek | groq | openrouter | local | gemini | openai | rule_based
        'github_models_token' => env('GITHUB_MODELS_TOKEN'),
        'github_model' => env('GITHUB_MODELS_MODEL', 'openai/gpt-4o-mini'),
        'deepseek_api_key' => env('DEEPSEEK_API_KEY'),
        'deepseek_model' => env('DEEPSEEK_MODEL', 'deepseek-chat'),
        'groq_api_key' => env('GROQ_API_KEY'),
        'groq_model' => env('GROQ_MODEL', 'llama-3.3-70b-versatile'),
        'openrouter_api_key' => env('OPENROUTER_API_KEY'),
        'openrouter_model' => env('OPENROUTER_MODEL', 'openrouter/free'),
        'local_url' => env('LOCAL_AI_URL', 'http://127.0.0.1:8091/v1/chat/completions'),
        'local_model' => env('LOCAL_AI_MODEL', 'libre-gemma4-e4b'),
        'local_timeout' => (int) env('LOCAL_AI_TIMEOUT', 25),
        'gemini_api_key' => env('GEMINI_API_KEY'),
        'gemini_model' => env('GEMINI_MODEL', 'gemini-2.5-flash'),
        'openai_api_key' => env('OPENAI_API_KEY'),
        'openai_model' => env('OPENAI_MODEL', 'gpt-4o-mini'),
        'timeout' => (int) env('AI_TIMEOUT', 60),
    ],

];
