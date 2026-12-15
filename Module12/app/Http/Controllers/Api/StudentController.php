<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\StudentRequest;
use App\Http\Resources\StudentResource;
use App\Models\Student;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class StudentController extends Controller
{
    /**
     * GET /api/students?page=1&per_page=10&search=john
     */
    public function index(Request $request): JsonResponse
    {
        $perPage = min(max((int) $request->input('per_page', 10), 1), 50);
        $search = $request->input('search');

        $students = Student::query()
            ->when($search, fn ($q) => $q->where(fn ($inner) => $inner
                ->where('name', 'like', "%{$search}%")
                ->orWhere('email', 'like', "%{$search}%")
                ->orWhere('course', 'like', "%{$search}%")
                ->orWhere('student_number', 'like', "%{$search}%")
            ))
            ->latest()
            ->paginate($perPage);

        return response()->json(StudentResource::collection($students)->response()->getData(true));
    }

    /**
     * POST /api/students
     */
    public function store(StudentRequest $request): JsonResponse
    {
        $student = Student::create($request->validated());

        return response()->json(['data' => new StudentResource($student)], 201);
    }

    /**
     * GET /api/students/{student}
     */
    public function show(Student $student): JsonResponse
    {
        return response()->json(new StudentResource($student));
    }

    /**
     * PUT /api/students/{student}
     */
    public function update(StudentRequest $request, Student $student): JsonResponse
    {
        $student->update($request->validated());

        return response()->json(['data' => new StudentResource($student)]);
    }

    /**
     * DELETE /api/students/{student}
     */
    public function destroy(Student $student): JsonResponse
    {
        $student->delete();

        return response()->json(null, 204);
    }
}
