# Preview: pose an exported creature like client/CreatureRig.luau and Shared/Logic/Gait.luau do, and draw it
# from the side and the front in four moments of the walk. Needs numpy and matplotlib.
# usage: python preview_pose.py /tmp/hejkal.json /tmp/hejkal-walk.png
import json, sys, math
import numpy as np
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.collections import PolyCollection
def conv(p): return np.array([-p[0], p[2], p[1]])
def rot(axis, a):
    c, s = math.cos(a), math.sin(a)
    if axis == "x": return np.array([[1,0,0],[0,c,-s],[0,s,c]])
    if axis == "z": return np.array([[c,-s,0],[s,c,0],[0,0,1]])
def about(piv, R):  # 4x4 rotate about pivot
    M = np.eye(4); M[:3,:3] = R; M[:3,3] = piv - R @ piv; return M
def pose_mats(bones, phase, walk, t):
    # mirrors Gait.pose() and CreatureRig.solve(); keep the numbers in step
    ang = {}
    for side, sgn in (("L", 1), ("R", -1)):
        sw = math.sin(phase) * sgn
        ang["upperLeg"+side] = ("x", 0.55*walk*sw, 0)
        ang["lowerLeg"+side] = ("x", -0.7*walk*max(0.0, -math.cos(phase)*sgn) , 0)
        idle = 0.12*math.sin(t*1.7 + (0 if sgn>0 else 1.3))
        ang["upperArm"+side] = ("x", -0.7*walk*sw + idle, 0.3*walk*abs(sw) + 0.08*math.sin(t*2.3+sgn))
        ang["lowerArm"+side] = ("x", 0.3 + 0.4*walk*max(0.0, -sw), 0)
    piv = {b["name"]: conv(b["pivot"]) for b in bones}
    out = {}
    for b in bones:
        n = b["name"]
        if n == "body": out[n] = np.eye(4); continue
        def local(name):
            ax, a, flail = ang[name]
            sx = 1.0 if piv[name][0] > 0 else -1.0
            R = rot("x", a) @ rot("z", flail * sx)
            return about(piv[name], R)
        if n.startswith("lower"):
            out[n] = local("upper"+n[5:]) @ local(n)
        else:
            out[n] = local(n)
    return [out[b["name"]] for b in bones]
d = json.load(open(sys.argv[1])); P = np.array([conv(p) for p in d["v"]]); T = np.array(d["t"])
S = d["s"]; cols = np.array(d["c"])
def deform(mats):
    H = np.c_[P, np.ones(len(P))]
    out = np.zeros_like(P)
    for i, (b1, b2, w) in enumerate(S):
        out[i] = w*(mats[b1] @ H[i])[:3] + (1-w)*(mats[b2] @ H[i])[:3]
    return out
frames = [(0,0,0),(math.pi/2,1,0.5),(math.pi*1.5,1,1.0),(math.pi,1,1.5)]
fig, axs = plt.subplots(2, len(frames), figsize=(4*len(frames), 9))
for k,(ph,walk,t) in enumerate(frames):
    Q = deform(pose_mats(d["bones"], ph, walk, t))
    for row,(a,b,flip) in enumerate(((2,1,1),(0,1,1))):  # side: Z vs Y ; front: X vs Y
        ax = axs[row][k]
        tris = Q[T]
        depth = tris[:,:,0 if row==0 else 2].mean(1)
        order = np.argsort(-depth if row==0 else depth)
        polys = tris[order][:,:,[a,b]]
        fc = cols[T[order]].mean(1)
        # simple shading by normal
        n = np.cross(tris[order][:,1]-tris[order][:,0], tris[order][:,2]-tris[order][:,0]); n/=np.linalg.norm(n,axis=1,keepdims=True)+1e-9
        light = np.clip(0.45+0.55*np.abs(n[:, 0 if row==0 else 2]),0,1)[:,None]
        ax.add_collection(PolyCollection(polys, facecolors=np.clip(fc*light*1.8,0,1), edgecolors="none"))
        ax.set_xlim(Q[:,a].min()-0.5, Q[:,a].max()+0.5); ax.set_ylim(Q[:,b].min()-0.3,Q[:,b].max()+0.3); ax.set_aspect("equal"); ax.set_xticks([]); ax.set_yticks([])
        ax.set_title(("bok" if row==0 else "zepředu")+f"  fáze {ph:.1f}, chůze {walk}")
plt.tight_layout(); plt.savefig(sys.argv[2], dpi=60)
