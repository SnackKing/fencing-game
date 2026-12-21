"""Original garment lofts. Run in Blender background mode to rebuild OBJ assets."""
import bpy, math, os
from math import sin, cos, tau
from pathlib import Path
root = Path(__file__).resolve().parents[1] / "assets"

def loft(name, rows, folds):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    verts, faces = [], []
    n = 48
    for k, (y, rx, rz, z) in enumerate(rows):
        for j in range(n):
            a = j*tau/n
            crease = 1 + folds*(0.016*sin(9*a+k*.4) + .009*sin(15*a-k*.8) + .012*sin(k*2.2+4*a))
            verts.append((rx*cos(a)*crease, -z-rz*sin(a)*crease, y))
            if k:
                t = k*n+j
                u = k*n+(j+1)%n
                faces.append((t-n,t,u,u-n))
    faces.extend([tuple(range(n)),tuple(reversed(range(len(verts)-n,len(verts))))])
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.shade_smooth()
    sub = obj.modifiers.new('Tailoring','SUBSURF')
    sub.levels = 1
    bpy.ops.wm.obj_export(filepath=str(root/(name+'.obj')), export_materials=False,export_uv=False,export_normals=True,export_triangulated_mesh=True)

loft('jacket',[(-.08,.15,.106,0),(-.068,.19,.132,0),(.02,.19,.137,0),(.075,.177,.13,0),(.116,.164,.117,0),(.14,.17,.123,0),(.154,.164,.119,0),(.245,.158,.116,0),(.33,.181,.129,.005),(.433,.211,.143,.01),(.485,.227,.133,0),(.531,.234,.109,0),(.566,.177,.097,0),(.59,.088,.08,0),(.635,.078,.08,0)],1)
loft('visor',[(-.161,.045,.053,.023),(-.14,.101,.115,.032),(-.09,.124,.148,.025),(.018,.131,.162,.019),(.093,.121,.147,.011),(.145,.094,.099,0),(.169,.047,.055,0),(.173,.01,.01,0)],0)
loft('bib',[(-.32,.027,.03,.156),(-.286,.086,.051,.12),(-.234,.156,.105,.067),(-.192,.17,.136,.023),(-.119,.143,.142,.02),(-.075,.119,.115,.02)],1)
# Unit-length local Y garments. Joint endpoints are supplied by the IK solve.
def limb(name, profile):
    loft(name, [(t-.5,r,r*depth,0) for t,r,depth in profile], 1.4)
limb('sleeve', [(-.11,.042,.93),(-.035,.071,1),(.06,.082,1),(.2,.083,.96),(.48,.075,.97),(.69,.071,.98),(.79,.066,1),(.83,.069,1),(.87,.062,1),(.94,.065,1),(1.03,.062,1),(1.1,.034,1)])
limb('forearm', [(-.07,.036,1),(0,.06,.92),(.105,.065,.94),(.17,.063,1),(.23,.066,.99),(.29,.062,.99),(.47,.059,1),(.78,.048,.98),(.88,.046,1),(.91,.048,1),(1,.042,1)])
limb('breeches', [(-.15,.065,.87),(-.075,.102,.94),(.07,.111,.94),(.32,.103,1),(.63,.086,1),(.8,.076,.96),(.89,.078,.93),(.95,.075,.96),(1.04,.071,1),(1.12,.058,1)])
limb('sock', [(-.03,.058,1),(.09,.066,1),(.15,.064,1),(.18,.067,1),(.21,.063,1),(.36,.067,.94),(.5,.059,1),(.7,.045,1),(.88,.036,1),(.97,.039,1),(1.02,.039,1)])
