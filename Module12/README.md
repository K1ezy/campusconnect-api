# CampusConnect Module 12 API

This Laravel API continues Module 11 with complete announcement and event CRUD, RSVP deadline checks, schedule and notification isolation, and a persisted rule-based chatbot with history.

## Run locally

1. Start XAMPP MySQL. This project is configured for the `campusconnect_db` database on port `3307`.
2. On first setup only, run `php artisan migrate --seed` to create and populate the database. It has already been run in this workspace.
3. Start the server with `php artisan serve --port=8000`. On Windows, if `artisan serve` reports an environment block size error, run `php -S 127.0.0.1:8000 -t public public/index.php` instead.
4. Run `php vendor/phpunit/phpunit/phpunit --no-progress` for the automated suite.
5. Test the API in Bruno using the seeded student, faculty, and admin accounts.

For Android emulators, Flutter calls the host at `10.0.2.2`. For Flutter web or a physical device, set `API_BASE_URL` with `--dart-define` to an address reachable by that client.
