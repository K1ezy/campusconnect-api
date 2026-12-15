<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Traits\ApiResponseTrait;
use Illuminate\Http\JsonResponse;

class ScheduleController extends Controller
{
    use ApiResponseTrait;

    /**
     * GET /api/v1/schedules
     */
    public function index(): JsonResponse
    {
        $schedules = [
            [
                'id' => 1,
                'course_code' => 'CS323',
                'course_title' => 'Mobile Computing',
                'day' => 'Monday',
                'time' => '08:00 - 11:00',
                'room' => 'Lab 3',
            ],
            [
                'id' => 2,
                'course_code' => 'CS324',
                'course_title' => 'Web Systems & Technologies',
                'day' => 'Wednesday',
                'time' => '13:00 - 16:00',
                'room' => 'Lab 2',
            ],
        ];

        return $this->successResponse($schedules, 'Schedules retrieved successfully.');
    }
}
