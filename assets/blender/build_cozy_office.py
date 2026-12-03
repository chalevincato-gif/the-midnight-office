"""Reassemble the original Blender furniture in a larger Casework office."""
import math
import random
import re
import sys
from pathlib import Path

import bpy
from mathutils import Matrix

sys.path.insert(0, str(Path(__file__).resolve().parent))

from generate_office_environment import (
    add_box, add_collider, add_cylinder, add_station, batch_collection, frame,
    godot_to_blender, lathe, line, material_color, material_from_image, quad,
)
import generate_office_environment as original

ROOT = Path(original.ROOT)
CCTV_SHIFT = (4.60, 0, 0)
CCTV_RELOCATION = -5.39
ARCHIVE_SHIFT = (5.15, 0, 3.48)
SOFA_OLD = (3.683, .239, 1.71)
SOFA_NEW = (-3.64, .239, 1.66)
CHAIR_OLD = (-2.78, .469, -1.92)
CHAIR_NEW = (7.06, .469, -1.48)
BOOK_OLD = (-4.104, 1.104, 1.64)
WINDOW_X = 2.78
H, T = 2.95, .16


def group(name):
    collection = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(collection)
    bpy.context.view_layer.active_layer_collection = bpy.context.view_layer.layer_collection.children[name]
    return collection


def translated(name, delta):
    for obj in bpy.data.collections[name].objects:
        obj.location += godot_to_blender(*delta)


def relocated(name, origin, destination, angle, copy_to=None):
    transform = (Matrix.Translation(godot_to_blender(*destination)) @ Matrix.Rotation(angle, 4, 'Z')
                 @ Matrix.Translation(-godot_to_blender(*origin)))
    for obj in list(bpy.data.collections[name].objects):
        if copy_to:
            clone = obj.copy()
            clone.data = obj.data.copy()
            copy_to.objects.link(clone)
            obj = clone
        obj.matrix_world = transform @ obj.matrix_world


def move_point(point, origin, destination, angle):
    x, y, z = [a - b for a, b in zip(point, origin)]
    return (destination[0] + x * math.cos(angle) + z * math.sin(angle),
            destination[1] + y, destination[2] - x * math.sin(angle) + z * math.cos(angle))


def surveillance_point(point):
    return (point[0] + CCTV_RELOCATION, point[1], point[2])


def original_collisions():
    text = (ROOT / "scenes/game/OfficeLayout.tscn").read_text(encoding="utf-8")
    sizes = dict(re.findall(r'id="([^"]+)"\]\s*size = Vector3\(([^)]+)\)', text))
    colliders = re.findall(r'name="([^"]+)" type="CollisionShape3D" parent="Collision"\]\s*position = Vector3\(([^)]+)\)\s*shape = SubResource\("([^"]+)"\)', text)
    for name, raw, ref in colliders:
        position = tuple(map(float, raw.split(",")))
        size = tuple(map(float, sizes[ref].split(",")))
        if name.startswith(("Desk", "Chair")):
            desk_overrides = {
                "DeskTop": ((-3.58, .814, -1.64), (.944, .078, 2.10)),
                "ChairSeat": ((-2.743, .272, -1.805), (.59, .54, .52)),
                "ChairBack": ((-2.50, .746, -1.805), size),
            }
            add_collider(name, *desk_overrides.get(name, (position, size)))
        if name.startswith(("CCTV", "Console")):
            console_overrides = {
                "CCTVTop": ((7.025, .778, -2.833), (2.841, .067, .767)),
                "CCTVBase0": ((5.945, .363, -2.867), size),
                "CCTVBase2": ((8.315, .363, -2.867), size),
            }
            at = tuple(a+b for a,b in zip(position, CCTV_SHIFT))
            at, size = console_overrides.get(name, (at, size))
            add_collider(name, surveillance_point(at), size)
        if name == "FilingCabinet0":
            add_collider(name, (9.005,.67,2.42), (.67,1.34,1.35))
        if name.startswith(("Settee", "CoffeeTable", "LoungeLamp")):
            add_collider(name, move_point(position, SOFA_OLD, SOFA_NEW, math.pi), size)
        if name == "Bookcase":
            add_collider("LibraryBookcase0", (7.29,1.455,5.005), (3.93,2.91,.51))
        if name.startswith("Chair"):
            review_chair = {
                "ChairSeat": ((7.06, .271, -1.448), (.52, .542, .59)),
                "ChairBack": ((7.06, .746, -1.205), (.527, .55, .123)),
            }
            at, size = review_chair[name]
            add_collider("Surveillance" + name, surveillance_point(at), size)
    add_collider("SurveillanceStorage", surveillance_point((8.994,1.074,-2.909)), (.595, 2.14, .505))
    add_collider("DeskSideCabinet", (-1.81, .41, -3.012), (.85, .82, .40))
    add_collider("CaseworkTable", (.18,.4,.46), (2.12,.80,1.02))
    add_collider("ArchiveStockroomReturn", (5.255,1.46,-.58), (2.11,2.92,.13))


def stations():
    for name, id_, center, dimensions in [
        ("MainDesk", "main_desk", (-3.17,1.115,-1.9), (.38,.60,.80)),
        ("Telephone", "telephone", (-3.18,.964,-.855), (.32,.318,.42)),
        ("EvidenceBoard", "evidence_board", (-1.33,1.763,-3.062), (2.39,1.26,.29)),
        ("CCTVStation", "cctv", (7.47,.856,-2.565), (.53,.13,.20)),
        ("Archive", "archive", (8.554,1.018,1.983), (.24,.30,.35)),
        ("ClosedRecords", "old_files", (8.551,1.017,2.42), (.24,.30,.35)),
        ("ArchiveChair", "archive_seat", (7.37,.69,2.72), (.75,.70,.68)),
        ("DeskChair", "desk_seat", (-2.74,.75,-1.805), (.64,.64,.60)),
        ("ReviewChair", "cctv_seat", (7.06,.736,-1.448), (.61,.63,.66)),
        ("LoungeSeat", "lounge_seat", (-3.56,.64,1.98), (.73,.27,.70)),
        ("DeskComputer", "computer", (-3.60,1.18,-2.035), (.19,.36,.48)),
        ("DeskDrawer", "desk_drawer", (-3.15,.565,-.885), (.18,.16,.43)),
        ("ReferenceBooks", "books", (5.93,1.353,4.735), (.21,.267,.145)),
        ("FootageReference", "books", (6.19,1.353,4.735), (.21,.267,.145)),
        ("PastLedger", "ledger", (7.31,.863,3.80), (.37,.10,.27)),
        ("Coffee", "coffee", (-2.42,.55,1.82), (.17,.18,.17)),
        ("WorkshopPlan", "workshop_plan", (-.18,.813,.50), (.57,.064,.39)),
        ("TableEvidence", "table_evidence", (.55,.831,.70), (.37,.096,.27)),
    ]:
        books = {"ReferenceBooks": "Observation notebook", "FootageReference": "Working with security footage"}
        if id_ in ("cctv", "cctv_seat"):
            center = surveillance_point(center)
        add_station(name, id_, books.get(name, name), center, dimensions)


def wall(name, axis, at, a, b, inward, m, y0=0, y1=H, trim=True):
    length, center = b-a, (a+b)/2
    def piece(label, along, y, depth, width, height, thickness, mat, bevel=0):
        pos = (along,y,at+inward*depth) if axis == "x" else (at+inward*depth,y,along)
        dims = (width,height,thickness) if axis == "x" else (thickness,height,width)
        return add_box(label, pos, dims, mat, bevel)
    piece(name, center, (y0+y1)/2, -T/2, length+T, y1-y0, T, m["wall"])
    pos = (center,(y0+y1)/2,at-inward*T/2) if axis == "x" else (at-inward*T/2,(y0+y1)/2,center)
    size = (length+T,y1-y0,T) if axis == "x" else (T,y1-y0,length+T)
    add_collider(name, pos, size)
    if not trim:
        return
    piece(name+" paneling",center,.485,.022,length,.97,.044,m["dark"])
    for y,h,d in [(.057,.11,.066),(.955,.052,.075),(2.887,.125,.080),(2.805,.024,.052)]:
        piece("Milled rail",center,y,d/2,length,h,d,m["wood"],.004)
    count = max(1, round(length/.86))
    pitch = length/count
    for index in range(count):
        if pitch < .26:
            break
        pos = a+(index+.5)*pitch
        piece("Recessed panel",pos,.50,.045,pitch-.157,.64,.021,m["wood"],.008)
        for y in (.143,.856):
            piece("Walnut bead",pos,y,.053,pitch-.09,.020,.014,m["edge"],.002)
        for sign in (-1,1):
            piece("Walnut stile",pos+sign*(pitch-.107)/2,.50,.053,.019,.7,.014,m["edge"],.002)


def architecture(m):
    for name,x0,x1,z0,z1 in [
        ("Office",-4.2,4.2,-3.3,3.3), ("Annex",4.2,9.45,-3.3,5.30), ("Foyer",-2.18,1.35,3.3,5.45),
    ]:
        w,d = x1-x0,z1-z0
        x,z = (x0+x1)/2,(z0+z1)/2
        quad(name+" parquet",(x,0,z),(w,0,0),(0,0,-d),m["floor"],(w/3.4,d/3.4))
        quad(name+" ceiling",(x,H,z),(w,0,0),(0,0,d),m["ceiling"],(w/2,d/2))
        add_collider(name+"Floor",(x,-.04,z),(w,.08,d))
        add_collider(name+"Ceiling",(x,H+.04,z),(w,.08,d))
    add_box("Annex timber threshold",(4.2,.009,.5),(.16,.019,3.4),m["edge"],.004)
    add_box("Vestibule threshold",(-.415,.009,3.3),(3.53,.019,.16),m["edge"],.004)
    for segment in [
        ("NorthWall","x",-3.3,-4.2,9.45,1), ("WestWall","z",-4.2,-3.3,3.3,1),
        ("EastWall","z",9.45,-3.3,5.30,-1), ("AnnexSouth","x",5.30,4.2,9.45,-1),
        ("AnnexReturn","z",4.2,3.30,5.30,1), ("OfficeSouthLeft","x",3.3,-4.2,-2.18,-1),
        ("FoyerWest","z",-2.18,3.3,5.45,1), ("FoyerEast","z",1.35,3.3,5.45,-1),
        ("EntryWall","x",5.45,-2.18,1.35,-1), ("NorthPier","z",4.20,-3.3,-1.36,-1),
        ("SouthPier","z",4.20,2.26,3.30,-1), ("WindowJambLeft","x",3.3,1.35,1.52,-1),
        ("WindowJambRight","x",3.3,4.04,4.20,-1),
    ]:
        wall(*segment,m)
    wall("SillWall","x",3.3,1.52,4.04,-1,m,0,.77,False)
    wall("WindowLintel","x",3.3,1.52,4.04,-1,m,2.65,H,False)
    add_collider("OfficeGlazing",(WINDOW_X,1.71,3.33),(2.52,1.89,.043))
    add_box("Window sill",(WINDOW_X,.765,3.22),(2.71,.099,.30),m["edge"],.011)
    frame("Window casing",(WINDOW_X,1.70,3.285),2.68,1.99,.16,.095,m["dark"])
    for x in (1.99,2.78,3.57):
        add_box("Tall mullion",(x,1.71,3.256),(.055,1.78,.075),m["dark"],.006)
    add_box("Window transom",(WINDOW_X,2.23,3.251),(2.54,.046,.078),m["dark"],.004)
    for x in (1.57,4.0):
        add_box("Tied cloth curtain",(x,1.76,3.10),(.11,1.79,.17),m["red"],.040)
        add_box("Curtain tieback",(x,1.57,3.015),(.12,.035,.035),m["brass"],.008)
    add_box("Curtain rod",(WINDOW_X,2.73,3.10),(2.88,.033,.041),m["brass"],.008)
    for x in (-3.04,.50,3.60,6.1,8.55):
        z0,z1 = (-3.29,3.28) if x < 4 else (-3.29,5.29)
        add_box("Ceiling joist",(x,2.888,(z0+z1)/2),(.127,.123,z1-z0),m["dark"],.006)
    for z in (-2.30,.39,2.80):
        add_box("Cross tie",(2.615,2.854,z),(13.63,.16,.145),m["wood"],.008)
    for z in (-1.36,2.26):
        add_box("Transom pier",(4.20,1.46,z),(.24,2.91,.15),m["dark"],.013)
    add_box("Annex transom",(4.2,2.74,.45),(.22,.41,3.65),m["dark"],.012)
    for x in (6.31,7.95,9.33):
        add_box("Surveillance partition stile",(x,1.24,-.58),(.11,2.48,.12),m["dark"],.006)
    for y in (.075,.91,1.59,2.46):
        add_box("Surveillance partition rail",(7.83,y,-.58),(3.12,.11,.12),m["dark"],.003)
    add_box("Partition solid base",(7.83,.47,-.58),(3.10,.82,.082),m["wood"],.007)
    add_collider("SurveillanceScreen",(7.83,1.24,-.58),(3.12,2.48,.12))
    for cx,cz,w,d in [(-2.75,-1.69,2.78,2.94),(-2.92,1.65,2.49,2.53),(7.28,3.76,3.40,2.46)]:
        quad("Woven rug",(cx,.013,cz),(w,0,0),(0,0,-d),m["rug"])

def details(m):
    dark,walnut,oil=m["dark"],m["wood"],m["edge"]
    add_box("Vestibule oak door",(-.68,1.18,5.395),(1.12,2.36,.11),dark,.019)
    frame("Vestibule architrave",(-.68,1.26,5.322),1.32,2.52,.11,.093,walnut)
    for y,h in ((.49,.66),(1.54,1.15)):
        add_box("Solid door panel",(-.68,y,5.322),(.81,h,.042),walnut,.014)
        frame("Door inset",(-.68,y,5.294),.76,h-.07,.018,.025,oil)
    add_box("Entry brass plaque",(-.68,1.88,5.272),(.44,.12,.027),m["brass"],.008)
    add_box("Entry brass lever",(-.26,1.02,5.254),(.17,.039,.068),m["brass"],.009)
    add_box("Umbrella stand",(-1.9,.29,5.04),(.33,.58,.30),m["metal"],.030)
    lathe("Coat rack turned foot",(1.05,.01,5.10),[(0,.18),(.03,.18),(.055,.12),(.095,.055)],dark)
    add_cylinder("Coat rack post",(1.05,.97,5.10),.028,1.83,oil)
    for i in range(4):
        a=i*math.pi/2+.25
        p=(1.05+math.sin(a)*.13,1.72,5.10+math.cos(a)*.13)
        line("Bent brass hook",[(1.05,1.68,5.1),p,(p[0],1.82,p[2])],.014,m["brass"])
    coat=material_color("Camel wool",(.205,.125,.074),.94)
    add_box("Hanging coat body",(1.06,1.21,4.945),(.32,.77,.10),coat,.062)
    add_box("Hanging coat collar",(1.06,1.60,4.898),(.24,.14,.079),coat,.030)
    for side in (-1,1):
        add_box("Hanging coat sleeve",(1.06+side*.20,1.23,4.938),(.13,.59,.098),coat,.043,yaw=side*6)
    mirror=material_color("Smoked dressing mirror",(.17,.225,.23),.18,.72,.20)
    add_box("Mirror polished face",(-2.114,1.21,4.25),(.03,1.84,.59),mirror,.004)
    for z in (3.92,4.58):
        add_box("Mirror mahogany stile",(-2.082,1.21,z),(.089,1.96,.065),dark,.010)
    for y in (.24,2.18):
        add_box("Mirror mahogany rail",(-2.082,y,4.25),(.089,.075,.718),dark,.010)
    for z,y,mat in [(-2.28,1.92,m["floor_plan"]),(.42,2.0,m["street_print"]),(2.14,1.76,m["photo1"])]:
        width,height=(.68,.58) if z<0 else (.49,.43)
        quad("Personal office print",(-4.135,y,z),(0,0,-width),(0,height,0),mat)
        for p in (-1,1):
            add_box("Picture walnut stile",(-4.121,y,z+p*(width+.035)/2),(.048,height+.10,.046),dark,.003)
            add_box("Picture walnut rail",(-4.121,y+p*(height+.035)/2,z),(.048,.042,width+.06),dark,.003)
    for x in (7.00,8.16):
        for z in (3.99,4.42):
            lathe("Archive table leg",(x,0,z),[(0,.034),(.06,.03),(.56,.036),(.79,.046)],walnut,12)
    add_box("Archive reading table",(7.58,.805,4.205),(1.36,.068,.66),oil,.018)
    add_collider("ArchiveReadingTable",(7.55,.4,3.88),(1.27,.80,.69))
    add_collider("ArchiveChairSeat",(7.37,.23,2.72),(.71,.46,.64))
    add_collider("ArchiveChairBack",(7.37,.738,2.429),(.70,.53,.15))
    add_collider("ArchiveGlassCabinet",(4.535,1.15,4.355),(.60,2.30,1.50))
    add_collider("ArchiveLadder",(5.563,.94,4.298),(.36,1.88,.30))
    add_box("Clothbound ledger",(7.64,.861,4.11),(.35,.048,.253),m["red"],.006,yaw=-9)
    add_box("Ledger paper block",(7.65,.872,4.11),(.328,.029,.234),m["paper"],.003,yaw=-9)
    add_box("Ledger cover",(7.64,.891,4.11),(.35,.018,.252),m["red"],.004,yaw=-9)
    add_box("Ledger title slip",(7.64,.902,4.102),(.20,.005,.065),m["paper"],.001,yaw=-9)
    add_box("Pencil beside ledger",(7.91,.854,4.131),(.166,.012,.012),m["brass"],.003,yaw=-12)
    for x,z,mat in [(-3.24,-2.06,m["red"]),(-3.44,-2.34,m["navy"]),(-3.29,-1.68,m["paper"])]:
        add_box("Desk stationery",(x,.825,z),(.205,.031,.16),mat,.004,yaw=12)
    for pot,(x,z) in enumerate([(4.51,2.98),(9.16,3.52),(-1.99,5.10)]):
        lathe("Glazed planter",(x,0,z),[(0,.105),(.05,.115),(.26,.154),(.28,.154),(.29,.145)],m["metal"])
        add_collider(f"Planter{pot}",(x,.15,z),(.31,.30,.31))
        for i in range(7):
            angle=i*math.tau/7
            dx,dz=math.cos(angle)*.18,math.sin(angle)*.18
            top=(x+dx,.50+.08*(i%3),z+dz)
            line("Houseplant stem",[(x,.22,z),(x+dx*.6,.42,z+dz*.6),top],.008,m["green"])
            leaf=add_box("Broad waxy leaf",top,(.18,.022,.082),m["green"],.010,yaw=-math.degrees(angle))
            leaf.rotation_euler.y=.30
    for x,z in [(1.06,-1.88),(7.55,2.95),(-.38,4.41)]:
        line("Pendant suspension",[(x,2.94,z),(x,2.65,z)],.014,m["black"])
        lathe("Bronze pendant",(x,2.59,z),[(0,.285),(.03,.28),(.14,.18),(.22,.076)],m["brass"],24)
        add_cylinder("Etched pendant diffuser",(x,2.596,z),.239,.034,m["bulb"],24)


def city():
    rng=random.Random(49)
    stone=[material_color("Night facade "+str(i),c,.91,0,.36) for i,c in enumerate([
        (.035,.058,.086),(.066,.082,.102),(.109,.105,.109),(.058,.083,.104),(.087,.066,.072)])]
    roof=material_color("City parapet",(.046,.065,.092),.92,0,.34)
    windows=[material_color("City window "+str(i),c,.84,0,e) for i,(c,e) in enumerate([
        ((.091,.135,.176),.52),((.40,.57,.73),.76),((.68,.49,.24),.81),
        ((.93,.68,.33),1.05),((.24,.40,.54),.70),((.21,.31,.40),.49)])]
    glass=[([],[]) for _ in windows]

    def lite(x,y,z,w,h,material,side=0):
        v,f=glass[material]
        n=len(v)
        shift=[(0,-h/2,-w/2),(0,-h/2,w/2),(0,h/2,w/2),(0,h/2,-w/2)] if side else [
            (-w/2,-h/2,0),(w/2,-h/2,0),(w/2,h/2,0),(-w/2,h/2,0)]
        v.extend(godot_to_blender(x+dx,y+dy,z+dz) for dx,dy,dz in shift)
        f.append((n,n+1,n+2,n+3) if side < 0 else (n+3,n+2,n+1,n))

    lots=[
        (-7.75,10.0,3.7,5.0,2.15),(-2.2,9.15,3.4,3.5,.48),(4.34,12.0,3.95,4.5,3.12),
        (9.35,8.9,3.85,3.6,2.35),(14.3,13.1,4,5.5,7.8),(-12.4,15.7,4.7,6.1,7.8),
        (-7.0,19.3,5.15,5.0,10.9),(-.10,19.0,5.1,5.3,8.5),(7.7,21.3,6.0,5.4,12.9),
        (16.7,22.8,5.4,5.9,10.2),(-20.5,26.0,6.7,6.9,14.4),(-11.1,34,6.5,7.1,18.2),
        (-2.47,30.4,6.2,4.8,15.8),(3.65,38.2,5.6,5.9,21.0),(11.1,32.7,5.2,6.1,17.3),
        (18.5,37.1,5.4,5.6,20.8),(26.0,31.1,7.2,6.5,14.3),(-15.7,45,6.0,7.1,24.1),
        (26.90,48,8.5,6.7,25.9),(0.5,48,6.1,8.1,22.2),
    ]
    for index,(x,z,w,d,top) in enumerate(lots):
        base=-10.0
        mat=stone[index%len(stone)]
        add_box("Masonry city mass",(x,(base+top)/2,z),(w,top-base,d),mat,.025)
        add_box("Roof coping",(x,top+.10,z),(w+.14,.20,d+.15),roof,.018)
        add_box("Roof service bulkhead",(x+w*.22,top+.46,z+.27),(w*.24,.78,d*.38),mat,.032)
        if index%4==1:
            lathe("Rooftop water tank",(x-w*.21,top+.15,z+.25),[(0,.31),(.13,.31),(.20,.42),(.79,.42),(.93,.32)],roof,14)
        step=1.24 if z<24 else 1.65
        count=max(2,int(w/.81))
        for floor in range(int((top-base)/step)):
            y=top-.61-floor*step
            if y < -6.7:
                break
            if index < 10 and floor % 3 == 0:
                add_box("Masonry sill course",(x,y-.39,z-d/2),(w+.03,.093,.16),roof,.008)
            for f in range(count):
                xx=x-w/2+(f+.5)*w/count
                shade=rng.choices(range(6),[38,13,19,9,12,9])[0]
                lite(xx,y,z-d/2-.025,.46,step*.53,shade)
            for side in (-1,1):
                for k in range(1,int(d/.95)):
                    zz=z-d/2+k*.91
                    lite(x+side*(w/2+.025),y,zz,.45,step*.50,rng.randrange(6),side)
    for idx,(verts,faces) in enumerate(glass):
        data=bpy.data.meshes.new("City window tiles "+str(idx))
        data.from_pydata(verts,[],faces)
        data.materials.append(windows[idx])
        obj=bpy.data.objects.new(data.name,data)
        bpy.context.view_layer.active_layer_collection.collection.objects.link(obj)


def main():
    bpy.ops.wm.open_mainfile(filepath=str(ROOT/"assets/blender/office_environment.blend"))
    for name in ("Room architecture","Window and entrance","Framed office prints"):
        collection=bpy.data.collections[name]
        for obj in list(collection.objects):
            bpy.data.objects.remove(obj,do_unlink=True)
        bpy.data.collections.remove(collection)
    names={"wood":"Walnut","dark":"Dark walnut","edge":"Oiled walnut","floor":"Oak planks",
        "wall":"Olive plaster","ceiling":"Warm plaster","brass":"Aged brass","black":"Bakelite",
        "metal":"Olive enamel","green":"Banker's glass","red":"Burgundy cloth","navy":"Blue book cloth",
        "paper":"Office paper","rug":"Burgundy wool","floor_plan":"Workshop plan",
        "street_print":"Downtown survey","photo1":"Archive print 1","bulb":"Lamp diffuser"}
    m={key:bpy.data.materials[name] for key,name in names.items()}
    parquet=ROOT/"assets/textures/herringbone_parquet_diff_1k.jpg"
    if parquet.exists():
        texture=bpy.data.images.load(str(parquet),check_existing=True)
        texture.pack()
        m["floor"]=material_from_image("Worn herringbone parquet",texture,.66)
    translated("Surveillance console",CCTV_SHIFT)
    translated("Filing cabinets",ARCHIVE_SHIFT)
    relocated("Lounge",SOFA_OLD,SOFA_NEW,math.pi)
    bpy.context.view_layer.update()
    relocated("Desk chair",CHAIR_OLD,CHAIR_NEW,-math.pi/2,group("Review chair"))
    relocated("Bookcase",BOOK_OLD,(8.08,1.104,5.10),math.pi/2,group("Archive shelves"))
    relocated("Bookcase",BOOK_OLD,(6.72,1.104,5.10),math.pi/2)
    group("Office architecture")
    architecture(m)
    group("Personal details")
    details(m)
    group("Beside the city")
    city()
    original_collisions()
    stations()
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/"assets/blender/cozy_office.blend"))
    for collection in list(bpy.context.scene.collection.children):
        if collection.objects:
            batch_collection(collection)
    original.LAYOUT_PATH=str(ROOT/"scenes/game/CozyOfficeLayout.tscn")
    original.write_layout()
    bpy.ops.export_scene.gltf(filepath=str(ROOT/"assets/models/cozy_office.glb"),export_format="GLB",export_yup=True)


if __name__=="__main__":
    main()
