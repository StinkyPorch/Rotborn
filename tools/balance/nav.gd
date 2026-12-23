extends Node3D
# stands in for an enemy so a bot can use the game's own pathing (nav_grid.gd steer)
var _nav_path := PackedVector2Array()
var _nav_direct := true
var _nav_age := 9.0
var _nav_every := 1.0
var _nav_goal := Vector2i(-999, -999)
var _nav_job := []
var _nav_see := false
var _nav_look := 0.0
var _dt := 1.0 / 60.0
var _nav_i := 1
var _nav_big := false
var _nav_over := false
var _nav_len := 0.0
var _over_no := 1e12   # heroes walk round, they never climb over
