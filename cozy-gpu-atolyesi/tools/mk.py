import math
def T(rx,ry,rz,o,s=1):
    # Godot YXZ euler -> row-major basis
    x,y,z=[math.radians(a) for a in(rx,ry,rz)]
    def m(a,b): return [[sum(a[i][k]*b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
    Y=[[math.cos(y),0,math.sin(y)],[0,1,0],[-math.sin(y),0,math.cos(y)]];X=[[1,0,0],[0,math.cos(x),-math.sin(x)],[0,math.sin(x),math.cos(x)]];Z=[[math.cos(z),-math.sin(z),0],[math.sin(z),math.cos(z),0],[0,0,1]]
    B=m(m(Y,X),Z); return 'Transform3D('+', '.join('%.5g'%(v*s) for r in B for v in r)+', '+', '.join('%.5g'%v for v in o)+')'
def look(p,t):
    import numpy as np
    p,t=np.array(p,float),np.array(t,float); z=(p-t)/np.linalg.norm(p-t); x=np.cross([0,1,0],z); x/=np.linalg.norm(x); y=np.cross(z,x); B=np.stack([x,y,z],1)
    return 'Transform3D('+', '.join('%.5g'%v for r in B for v in r)+', '+', '.join('%.5g'%v for v in p)+')'
snd=['rain','fan','purr','snap','drill','tap','done']
ext=[('Script','res://scripts/main.gd','script'),('PackedScene','res://models/room.glb','room'),('PackedScene','res://models/bench.glb','bench'),('PackedScene','res://models/glass.glb','glass'),('PackedScene','res://models/gpu.glb','gpu'),('Shader','res://shaders/steam.gdshader','steam'),('Texture2D','res://textures/gpu_shadow.png','shadow'),('Theme','res://scenes/theme.tres','theme')]+[('AudioStream',f'res://sounds/{s}.ogg','s_'+s) for s in snd]
o='[gd_scene format=3]\n\n'+''.join(f'[ext_resource type="{a}" path="{b}" id="{c}"]\n' for a,b,c in ext)
o+='''
[sub_resource type="ProceduralSkyMaterial" id="skymat"]
sky_top_color = Color(0.36, 0.42, 0.52, 1)
sky_horizon_color = Color(0.86, 0.66, 0.46, 1)
ground_bottom_color = Color(0.2, 0.13, 0.09, 1)
ground_horizon_color = Color(0.55, 0.38, 0.26, 1)
sun_angle_max = 0.0

[sub_resource type="Sky" id="sky"]
sky_material = SubResource("skymat")
radiance_size = 1

[sub_resource type="Environment" id="env"]
background_mode = 1
background_color = Color(0.09, 0.065, 0.055, 1)
sky = SubResource("sky")
ambient_light_source = 2
ambient_light_color = Color(0.86, 0.74, 0.66, 1)
ambient_light_energy = 0.42
reflected_light_source = 2
tonemap_mode = 4
tonemap_exposure = 1.0

[sub_resource type="ShaderMaterial" id="steam_mat"]
shader = ExtResource("steam")

[sub_resource type="QuadMesh" id="steam_mesh"]
material = SubResource("steam_mat")
size = Vector2(0.2, 0.42)

[sub_resource type="StandardMaterial3D" id="shadow_mat"]
transparency = 1
shading_mode = 0
albedo_color = Color(0.05, 0.03, 0.03, 0.85)
albedo_texture = ExtResource("shadow")

[sub_resource type="PlaneMesh" id="shadow_mesh"]
material = SubResource("shadow_mat")
size = Vector2(1.95, 1.2)

[node name="Main" type="Node3D"]
script = ExtResource("script")

[node name="Room" parent="." instance=ExtResource("room")]

[node name="Bench" parent="." instance=ExtResource("bench")]

[node name="Glass" parent="." instance=ExtResource("glass")]

'''
g=T(0,-9,0,(.12,1.02,-.56),1.05)
o+=f'''[node name="GpuShadow" type="MeshInstance3D" parent="."]
transform = {T(0,-9,0,(.10,1.0195,-.53))}
cast_shadow = 0
mesh = SubResource("shadow_mesh")

[node name="Gpu" parent="." instance=ExtResource("gpu")]
transform = {g}

[node name="Steam" type="MeshInstance3D" parent="."]
transform = {T(0,0,0,(-.98,1.40,-.32))}
cast_shadow = 0
mesh = SubResource("steam_mesh")

[node name="WorldEnvironment" type="WorldEnvironment" parent="."]
environment = SubResource("env")

[node name="LampLight" type="SpotLight3D" parent="."]
transform = {look((.90,2.35,-1.15),(.10,1.0,-.52))}
light_color = Color(1, 0.76, 0.5, 1)
light_energy = 5.5
shadow_enabled = true
shadow_bias = 0.02
shadow_normal_bias = 0.6
shadow_blur = 1.6
spot_range = 4.5
spot_attenuation = 0.8
spot_angle = 48.0

[node name="WindowLight" type="DirectionalLight3D" parent="."]
transform = {look((-1.35,2.6,-1.9),(-.2,1.0,.2))}
light_color = Color(0.62, 0.76, 1, 1)
light_energy = 0.35

[node name="FrontFill" type="DirectionalLight3D" parent="."]
transform = {look((2.5,3.2,3.5),(0,1,-.5))}
light_color = Color(1, 0.86, 0.7, 1)
light_energy = 0.4

[node name="Camera" type="Camera3D" parent="."]
transform = {look((3.3,4.9,6.6),(-.1,1.12,-.45))}
current = true
fov = 27.1
near = 0.1
far = 40.0

[node name="Sounds" type="Node" parent="."]

'''
vol=dict(rain=-13,fan=-16,purr=-60,snap=-4,drill=-10,tap=-8,done=-9)
o+=''.join(f'[node name="{s.capitalize()}" type="AudioStreamPlayer" parent="Sounds"]\nstream = ExtResource("s_{s}")\nvolume_db = {vol[s]}.0\n\n' for s in snd)
o+='''[node name="Ui" type="CanvasLayer" parent="."]

[node name="Root" type="Control" parent="Ui"]
layout_mode = 3
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2
mouse_filter = 2
theme = ExtResource("theme")

[node name="Tags" type="HBoxContainer" parent="Ui/Root"]
layout_mode = 1
anchors_preset = 7
anchor_left = 0.5
anchor_top = 1.0
anchor_right = 0.5
anchor_bottom = 1.0
offset_top = -92.0
offset_bottom = -28.0
grow_horizontal = 2
grow_vertical = 0
theme_override_constants/separation = 20
alignment = 1

[node name="ViewButton" type="Button" parent="Ui/Root/Tags"]
unique_name_in_owner = true
custom_minimum_size = Vector2(200, 64)
layout_mode = 2
text = "Masaya otur"

[node name="OpenButton" type="Button" parent="Ui/Root/Tags"]
unique_name_in_owner = true
custom_minimum_size = Vector2(240, 64)
layout_mode = 2
text = "Parçalarına ayır"
'''
open('scenes/main.tscn','w').write(o)
def sb(i,bg,edge,dy):
    return f'''[sub_resource type="StyleBoxFlat" id="{i}"]
content_margin_left = 28.0
content_margin_top = {10+dy}.0
content_margin_right = 28.0
content_margin_bottom = {12-dy}.0
bg_color = Color({bg}, 1)
border_width_bottom = {5-dy*2}
border_color = Color({edge}, 1)
corner_radius_top_left = 6
corner_radius_top_right = 8
corner_radius_bottom_right = 6
corner_radius_bottom_left = 9
expand_margin_top = {-dy}.0
shadow_color = Color(0.08, 0.04, 0.03, 0.35)
shadow_size = 5
shadow_offset = Vector2(0, 3)

'''
open('scenes/theme.tres','w').write('[gd_resource type="Theme" format=3]\n\n[ext_resource type="FontFile" path="res://fonts/patrick-hand-400.ttf" id="hand"]\n\n'+sb('n','0.96, 0.915, 0.82','0.77, 0.65, 0.49',0)+sb('h','0.99, 0.95, 0.87','0.77, 0.65, 0.49',0)+sb('p','0.90, 0.83, 0.71','0.70, 0.57, 0.42',2)+'''[sub_resource type="StyleBoxEmpty" id="e"]

[resource]
default_font = ExtResource("hand")
default_font_size = 30
Button/colors/font_color = Color(0.27, 0.19, 0.14, 1)
Button/colors/font_hover_color = Color(0.27, 0.19, 0.14, 1)
Button/colors/font_pressed_color = Color(0.27, 0.19, 0.14, 1)
Button/colors/font_focus_color = Color(0.27, 0.19, 0.14, 1)
Button/colors/font_hover_pressed_color = Color(0.27, 0.19, 0.14, 1)
Button/font_sizes/font_size = 30
Button/styles/normal = SubResource("n")
Button/styles/hover = SubResource("h")
Button/styles/pressed = SubResource("p")
Button/styles/focus = SubResource("e")
''')
# soft contact shadow, darkest under the card
from PIL import Image,ImageDraw,ImageFilter
im=Image.new('L',(512,315),0); d=ImageDraw.Draw(im); k=512/1.95
def rr(w,h,a,ox=0,oy=0): 
    l=Image.new('L',im.size,0); ImageDraw.Draw(l).rounded_rectangle((256+ox-w*k/2,157+oy-h*k/2,256+ox+w*k/2,157+oy+h*k/2),12,fill=a); return l
from PIL import ImageChops
im=ImageChops.lighter(rr(1.30,.62,235).filter(ImageFilter.GaussianBlur(7)),rr(1.42,.72,150,-10,12).filter(ImageFilter.GaussianBlur(26)))
o=Image.new('RGBA',im.size,(255,255,255,0)); o.putalpha(im); o.save('textures/gpu_shadow.png')
