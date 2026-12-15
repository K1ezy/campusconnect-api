<?php

namespace Database\Seeders;

use App\Models\Student;
use Illuminate\Database\Seeder;

class StudentSeeder extends Seeder
{
    public function run(): void
    {
        $students = [
            ['name' => 'Juan dela Cruz', 'email' => 'juan@nemsu.edu.ph', 'course' => 'BSCS', 'year_level' => 2, 'student_number' => '2024-0001'],
            ['name' => 'Maria Clara Santos', 'email' => 'maria@nemsu.edu.ph', 'course' => 'BSIT', 'year_level' => 3, 'student_number' => '2023-0012'],
            ['name' => 'Jose Rizalino Reyes', 'email' => 'jose@nemsu.edu.ph', 'course' => 'BSCS', 'year_level' => 4, 'student_number' => '2022-0045'],
            ['name' => 'Ana Patricia Lim', 'email' => 'ana@nemsu.edu.ph', 'course' => 'BSIS', 'year_level' => 1, 'student_number' => '2025-0101'],
            ['name' => 'Carlo Miguel Torres', 'email' => 'carlo@nemsu.edu.ph', 'course' => 'BSIT', 'year_level' => 2, 'student_number' => '2024-0088'],
            ['name' => 'Sofia Isabel Cruz', 'email' => 'sofia@nemsu.edu.ph', 'course' => 'BSCS', 'year_level' => 3, 'student_number' => '2023-0114'],
            ['name' => 'Gabriel Mendoza', 'email' => 'gabriel@nemsu.edu.ph', 'course' => 'BSIS', 'year_level' => 4, 'student_number' => '2022-0203'],
            ['name' => 'Bea Camille Navarro', 'email' => 'bea@nemsu.edu.ph', 'course' => 'BSCS', 'year_level' => 1, 'student_number' => '2025-0150'],
            ['name' => 'Mark Anthony Flores', 'email' => 'mark@nemsu.edu.ph', 'course' => 'BSIT', 'year_level' => 3, 'student_number' => '2023-0221'],
            ['name' => 'Katrina Mae Bautista', 'email' => 'katrina@nemsu.edu.ph', 'course' => 'BSCS', 'year_level' => 2, 'student_number' => '2024-0199'],
            ['name' => 'Daniel Joshua Ramos', 'email' => 'daniel@nemsu.edu.ph', 'course' => 'BSIS', 'year_level' => 2, 'student_number' => '2024-0244'],
            ['name' => 'Hannah Grace Villanueva', 'email' => 'hannah@nemsu.edu.ph', 'course' => 'BSIT', 'year_level' => 4, 'student_number' => '2022-0309'],
        ];

        foreach ($students as $student) {
            Student::updateOrCreate(
                ['email' => $student['email']],
                $student
            );
        }
    }
}
