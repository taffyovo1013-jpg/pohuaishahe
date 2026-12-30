shader_type spatial;
// 体素材质着色器:不用贴图,全部程序化。
// 顶点颜色 RGB = 底色(含环境光遮蔽),A = 材质编号。
// 每种材质有自己的图案(砖缝、木纹、瓷砖缝、集装箱波纹……)、粗糙度、金属度和凹凸感。

uniform bool body_mode = false;   // true: 图案跟着物体走(倒塌的大块、碎片)
uniform bool use_vcol = true;     // false: 用下面的 base_color / mat_id(碎片)
uniform vec4 base_color = vec4(0.6, 0.6, 0.6, 1.0);
uniform int mat_id = 1;
uniform int detail = 2;           // 0 只有粗糙度/金属度, 1 + 图案, 2 + 凹凸
uniform float rough_tab[32];
uniform float metal_tab[32];

varying vec3 ppos;
varying vec3 pnrm;
varying vec4 vcol;

void vertex() {
	if (body_mode) {
		ppos = VERTEX;
	} else {
		ppos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	}
	pnrm = NORMAL;
	vcol = COLOR;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.2);
		a *= 0.5;
	}
	return v;
}

vec2 face_uv(vec3 p, vec3 n) {
	vec3 a = abs(n);
	if (a.y >= a.x && a.y >= a.z) {
		return p.xz;
	}
	if (a.x >= a.z) {
		return p.zy;
	}
	return p.xy;
}

// h: 起伏高度(米), cmul: 底色乘数, mixc/mixa: 混入的颜色(如砖缝灰浆), rmod: 粗糙度修正
void pattern(int id, vec2 uv, out float h, out vec3 cmul, out vec3 mixc, out float mixa, out float rmod) {
	h = 0.0;
	cmul = vec3(1.0);
	mixc = vec3(0.5);
	mixa = 0.0;
	rmod = 0.0;

	if (id == 4) {
		// 砖墙
		float rowh = 0.075;
		float bw = 0.24;
		float row = floor(uv.y / rowh);
		float xo = uv.x + mod(row, 2.0) * 0.5 * bw;
		vec2 f = vec2(fract(xo / bw), fract(uv.y / rowh));
		float mortar = clamp(step(f.x, 0.035) + step(f.y, 0.09), 0.0, 1.0);
		float bid = hash12(vec2(floor(xo / bw), row));
		float grain = vnoise(uv * 60.0);
		h = (1.0 - mortar) * 0.006 + grain * 0.0006;
		cmul = vec3(0.78 + 0.35 * bid) * (0.9 + 0.2 * grain);
		mixc = vec3(0.72, 0.7, 0.66);
		mixa = mortar;
		rmod = mortar * 0.15;
	} else if (id == 5 || id == 1 || id == 28) {
		// 混凝土 / 基岩 / 钢板船体
		float n = fbm(uv * 7.0);
		float pits = smoothstep(0.78, 0.9, vnoise(uv * 40.0));
		h = n * 0.004 - pits * 0.003;
		cmul = vec3(0.82 + 0.3 * n) * (1.0 - 0.25 * pits);
		rmod = 0.05 * n;
	} else if (id == 2 || id == 27) {
		// 泥土 / 沙子
		float n = fbm(uv * 10.0);
		float sp = vnoise(uv * 70.0);
		h = n * 0.01 + sp * 0.002;
		cmul = vec3(0.75 + 0.45 * n) * (0.9 + 0.2 * sp);
	} else if (id == 3) {
		// 草地
		float n = fbm(uv * 18.0);
		float blades = vnoise(uv * 90.0);
		cmul = vec3(0.7 + 0.5 * n, 0.8 + 0.4 * n, 0.6 + 0.3 * blades);
		h = blades * 0.012;
		rmod = -0.05;
	} else if (id == 6 || id == 16) {
		// 木板
		float plank = floor(uv.x / 0.14);
		float fx = fract(uv.x / 0.14);
		float seam = clamp(step(fx, 0.04) + step(0.96, fx), 0.0, 1.0);
		float g = fbm(vec2(uv.x * 22.0 + plank * 5.3, uv.y * 1.6 + plank * 2.7));
		float rings = 0.5 + 0.5 * sin(g * 14.0);
		h = (1.0 - seam) * 0.002 + rings * 0.0012;
		cmul = vec3(0.7 + 0.5 * rings) * (0.9 + 0.2 * hash12(vec2(plank, 3.0)));
		mixc = vec3(0.1, 0.07, 0.04);
		mixa = seam * 0.8;
	} else if (id == 12) {
		// 树皮
		float g = fbm(vec2(uv.x * 16.0, uv.y * 1.5));
		h = g * 0.02;
		cmul = vec3(0.6 + 0.7 * g);
		rmod = 0.05;
	} else if (id == 7) {
		// 瓦片
		float rowh = 0.16;
		float row = floor(uv.y / rowh);
		float xo = uv.x + mod(row, 2.0) * 0.1;
		vec2 f = vec2(fract(xo / 0.2), fract(uv.y / rowh));
		float edge = clamp(step(f.y, 0.14) + step(f.x, 0.04), 0.0, 1.0);
		float bid = hash12(vec2(floor(xo / 0.2), row));
		h = (1.0 - edge) * 0.005;
		cmul = vec3(0.8 + 0.35 * bid) * (1.0 - 0.35 * edge);
	} else if (id == 18) {
		// 瓷砖
		vec2 g = fract(uv / 0.4);
		float grout = clamp(step(g.x, 0.03) + step(g.y, 0.03), 0.0, 1.0);
		h = (1.0 - grout) * 0.001;
		mixc = vec3(0.42, 0.42, 0.4);
		mixa = grout;
		cmul = vec3(0.95 + 0.08 * hash12(floor(uv / 0.4)));
		rmod = grout * 0.5 - 0.12;
	} else if (id == 9 || id == 22) {
		// 拉丝金属
		float br = vnoise(vec2(uv.x * 3.0, uv.y * 120.0));
		h = br * 0.0004;
		cmul = vec3(0.85 + 0.3 * br);
		rmod = (br - 0.5) * 0.2;
	} else if (id == 13 || id == 14) {
		// 油漆桶 / 座椅:横向凸筋
		float rib = 0.5 + 0.5 * sin(uv.y * 14.0);
		h = rib * 0.004;
		cmul = vec3(0.9 + 0.15 * rib);
	} else if (id >= 23 && id <= 26) {
		// 集装箱:竖向波纹 + 锈迹
		float c = 0.5 + 0.5 * sin(uv.x * 41.9);
		float rust = smoothstep(0.62, 0.9, fbm(uv * 3.0 + vec2(4.0, 1.0)));
		h = c * 0.012;
		cmul = vec3(0.8 + 0.3 * c);
		mixc = vec3(0.35, 0.17, 0.08);
		mixa = rust * 0.35;
		rmod = rust * 0.3;
	} else if (id == 17) {
		// 沥青
		float sp = vnoise(uv * 90.0);
		float n = fbm(uv * 6.0);
		h = sp * 0.003;
		cmul = vec3(0.75 + 0.35 * n) * (0.85 + 0.3 * sp);
	} else if (id == 21) {
		// 橡胶跑道
		float dots = step(0.7, vnoise(uv * 55.0));
		h = dots * 0.002;
		cmul = vec3(0.92 + 0.12 * vnoise(uv * 8.0)) * (1.0 - 0.1 * dots);
	} else if (id == 10 || id == 20) {
		// 石膏 / 白漆
		float n = fbm(uv * 14.0);
		h = n * 0.0015;
		cmul = vec3(0.92 + 0.12 * n);
	} else if (id == 11) {
		// 树叶
		float n = vnoise(uv * 50.0);
		float m = fbm(uv * 10.0);
		cmul = vec3(0.65 + 0.5 * m, 0.75 + 0.45 * n, 0.55 + 0.3 * n);
		h = n * 0.01;
	} else if (id == 19) {
		// 黑板:粉笔灰
		float n = fbm(uv * 6.0);
		mixc = vec3(0.85, 0.85, 0.82);
		mixa = smoothstep(0.55, 0.8, n) * 0.14;
	} else if (id == 29) {
		// 振金:紫色交错能量纹
		float a = abs(fract((uv.x + uv.y) * 3.0) - 0.5);
		float b = abs(fract((uv.x - uv.y) * 3.0) - 0.5);
		float line = 1.0 - smoothstep(0.02, 0.07, min(a, b));
		mixc = vec3(0.65, 0.35, 1.0);
		mixa = line * 0.8;
		h = line * 0.002;
		cmul = vec3(0.85 + 0.25 * vnoise(uv * 30.0));
		rmod = -0.05;
	} else if (id == 8) {
		cmul = vec3(0.9 + 0.15 * fbm(uv * 1.2));
	} else {
		float n = fbm(uv * 20.0);
		cmul = vec3(0.95 + 0.1 * n);
	}
}

void fragment() {
	int id = use_vcol ? int(vcol.a * 255.0 + 0.5) : mat_id;
	id = clamp(id, 0, 31);
	vec3 base = use_vcol ? vcol.rgb : base_color.rgb;
	vec3 albedo = pow(base, vec3(2.2));
	float rough = rough_tab[id];
	float metal = metal_tab[id];

	if (detail > 0) {
		vec2 uv = face_uv(ppos, pnrm);
		float fw = max(fwidth(uv.x), fwidth(uv.y));
		float fade = 1.0 - smoothstep(0.025, 0.1, fw);
		float h;
		vec3 cm;
		vec3 mc;
		float ma;
		float rm;
		pattern(id, uv, h, cm, mc, ma, rm);
		cm = mix(vec3(1.0), cm, fade);
		ma *= fade;
		rm *= fade;
		h *= fade;
		albedo = mix(albedo * cm, pow(mc, vec3(2.2)), ma);
		rough += rm;

		if (detail > 1 && fade > 0.01) {
			vec3 dpdx = dFdx(VERTEX);
			vec3 dpdy = dFdy(VERTEX);
			float dhx = dFdx(h);
			float dhy = dFdy(h);
			vec3 n0 = normalize(NORMAL);
			vec3 r1 = cross(dpdy, n0);
			vec3 r2 = cross(n0, dpdx);
			float det = dot(dpdx, r1);
			vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
			NORMAL = normalize(abs(det) * n0 - grad);
		}
	}

	ALBEDO = albedo;
	ROUGHNESS = clamp(rough, 0.04, 1.0);
	METALLIC = metal;
}
