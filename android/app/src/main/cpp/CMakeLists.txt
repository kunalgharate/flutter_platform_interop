cmake_minimum_required(VERSION 3.18.1)
project(native_math LANGUAGES C)

add_library(
    math
    SHARED
    native_math.c
)
