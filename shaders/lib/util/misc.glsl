/*
    Copyright (c) 2026 Josh Britain (jbritain)
    Licensed under a custom non-commercial license.
    See LICENSE for full terms.

    ┏┓┓•   
    ┃┓┃┓┏┓╋
    ┗┛┗┗┛┗┗

    By jbritain
    https://jbritain.net

*/

#ifndef MISC_GLSL
#define MISC_GLSL

// https://backend.orbit.dtu.dk/ws/portalfiles/portal/126824972/onb_frisvad_jgt2012_v2.pdf
mat3 generateTBN(vec3 n) {
  mat3 tbn;
  tbn[2] = n;
  if (n.z < -0.9) {
    tbn[0] = vec3(0.0, -1, 0);
    tbn[1] = vec3(-1, 0, 0);
  } else {
    float a = 1.0 / (1.0 + n.z);
    float b = -n.x * n.y * a;
    tbn[0] = vec3(1.0 - n.x * n.x * a, b, -n.x);
    tbn[1] = vec3(b, 1.0 - n.y * n.y * a, -n.y);
  }
  return tbn;
}

// by Zombye
// https://discord.com/channels/237199950235041794/525510804494221312/1118170604160421918
// https://ggx-research.github.io/publication/2023/06/09/publication-ggx.html
vec3 SampleVNDFGGX(
  vec3 viewerDirection, // Direction pointing towards the viewer, oriented such that +Z corresponds to the surface normal
  vec2 alpha, // Roughness parameter along X and Y of the distribution
  vec2 xy // Pair of uniformly distributed numbers in [0, 1)
) {
  // Transform viewer direction to the hemisphere configuration
  viewerDirection = normalize(
    vec3(alpha * viewerDirection.xy, viewerDirection.z)
  );

  // Sample a reflection direction off the hemisphere
  float phi = TAU * xy.x;
  float cosTheta = fma(1.0 - xy.y, 1.0 + viewerDirection.z, -viewerDirection.z);
  float sinTheta = sqrt(clamp(1.0 - cosTheta * cosTheta, 0.0, 1.0));
  vec3 reflected = vec3(vec2(cos(phi), sin(phi)) * sinTheta, cosTheta);

  // Evaluate halfway direction
  // This gives the normal on the hemisphere
  vec3 halfway = reflected + viewerDirection;

  // Transform the halfway direction back to hemiellispoid configuation
  // This gives the final sampled normal
  return normalize(vec3(alpha * halfway.xy, halfway.z));
}

// https://www.shadertoy.com/view/MtVGWz
//note: refitting weights to a +
//      (from https://advances.realtimerendering.com/s2016/Filmic%20SMAA%20v7.pptx , p 92 )
vec4 catmullRom5(sampler2D tex, vec2 uv) {
  vec2 texsiz = vec2(textureSize(tex, 0).xy);
  vec4 rtMetrics = vec4(1.0 / texsiz.xy, texsiz.xy);

  vec2 position = rtMetrics.zw * uv;
  vec2 centerPosition = floor(position - 0.5) + 0.5;
  vec2 f = position - centerPosition;
  vec2 f2 = f * f;
  vec2 f3 = f * f2;

  const float c = 0.4; //note: [0;1] ( SMAA_FILMIC_REPROJECTION_SHARPNESS / 100.0 )
  vec2 w0 = -c * f3 + 2.0 * c * f2 - c * f;
  vec2 w1 = (2.0 - c) * f3 - (3.0 - c) * f2 + 1.0;
  vec2 w2 = -(2.0 - c) * f3 + (3.0 - 2.0 * c) * f2 + c * f;
  vec2 w3 = c * f3 - c * f2;

  vec2 w12 = w1 + w2;
  vec2 tc12 = rtMetrics.xy * (centerPosition + w2 / w12);
  vec4 centerColor = texture(tex, vec2(tc12.x, tc12.y));

  vec2 tc0 = rtMetrics.xy * (centerPosition - 1.0);
  vec2 tc3 = rtMetrics.xy * (centerPosition + 2.0);
  vec4 color =
    vec4(texture(tex, vec2(tc12.x, tc0.y))) * (w12.x * w0.y) +
    vec4(texture(tex, vec2(tc0.x, tc12.y))) * (w0.x * w12.y) +
    vec4(centerColor) * (w12.x * w12.y) +
    vec4(texture(tex, vec2(tc3.x, tc12.y))) * (w3.x * w12.y) +
    vec4(texture(tex, vec2(tc12.x, tc3.y))) * (w12.x * w3.y);
  return color;
}

// https://gist.github.com/wwwtyro/beecc31d65d1004f5a9d
float raySphereIntersect(vec3 r0, vec3 rd, vec3 s0, float sr) {
  float a = dot(rd, rd);
  vec3 s0_r0 = r0 - s0;
  float b = 2.0 * dot(rd, s0_r0);
  float c = dot(s0_r0, s0_r0) - sr * sr;

  float disc = b * b - 4.0 * a * c;
  if (disc < 0.0) {
    return -1.0;
  }

  float sqrtDisc = sqrt(disc);
  float t0 = (-b - sqrtDisc) / (2.0 * a); // near root
  float t1 = (-b + sqrtDisc) / (2.0 * a); // far root

  if (t0 >= 0.0) return t0;  // outside the sphere, sphere in front
  if (t1 >= 0.0) return t1;  // inside the sphere: exit point
  return -1.0;               // sphere entirely behind the ray
}

bool raySphereIntersection(vec3 cameraPosition, vec3 direction, float radius, inout vec3 point){
  float t = raySphereIntersect(cameraPosition, direction, vec3(0.0), radius);
  
  point = cameraPosition + direction * t;
  return t >= 0.0;
}

bool raySphereIntersectionPlanet(vec3 c, vec3 direction, float altitude, inout vec3 point, float planetRadius){
  vec3 cameraPosition = vec3(0.0, c.y, 0.0);
  cameraPosition += vec3(0.0, planetRadius, 0.0);
  float t = raySphereIntersect(cameraPosition, direction, vec3(0.0), altitude + planetRadius);
  
  point = cameraPosition + direction * t - vec3(0.0, planetRadius, 0.0);
  point.xz += c.xz;
  return t >= 0.0;
}

float remap(float val, float oMin, float oMax, float nMin, float nMax) {
  return mix(nMin, nMax, linearstep(oMin, oMax, val));
}

bool rayPlaneIntersection(
  vec3 cameraPosition,
  vec3 direction,
  float height,
  inout vec3 point
) {
  vec3 normal = vec3(0.0, sign(cameraPosition.y - height), 0.0); // plane normal vector
  vec3 planePoint = vec3(0.0, height, 0.0); // point on the plane

  float NdotD = dot(normal, direction);
  if (NdotD == 0.0) {
    return false;
  }

  float t = dot(normal, planePoint - cameraPosition) / NdotD;

  point = cameraPosition + t * direction;

  return t >= 0;
}

vec3 intersectPlane(vec3 origin, vec3 dir, vec3 planeNormal, vec3 planePos) {
  float t = dot(planePos - origin, planeNormal) / dot(planeNormal, dir);

  return origin + t * dir;
}

// TODO: move this somewhere more sensible
vec3 unmapSphere(vec2 uv) {
  float phi = (uv.x - 0.5) * 2.0 * 3.14;
  float theta = (uv.y - 0.5) * 3.14;

  float y = sin(theta);
  float cosPhi = cos(phi);
  float sinPhi = sin(phi);
  float cosTheta = cos(theta);

  return vec3(cosTheta * cosPhi, y, cosTheta * sinPhi);
}

vec3 rotate(vec3 vector, vec3 axis, float angle) {
  // https://en.wikipedia.org/wiki/Rodrigues%27_rotation_formula
  vec2 sc = vec2(sin(angle), cos(angle));
  return sc.y * vector +
  sc.x * cross(axis, vector) +
  (1.0 - sc.y) * dot(axis, vector) * axis;
}

vec3 slerp(vec3 p0, vec3 p1, float t) {
  float dotp = dot(normalize(p0), normalize(p1));
  if (dotp > 0.9999 || dotp < -0.9999) {
    if (t <= 0.5) return p0;
    return p1;
  }
  float theta = acos(dotp);
  vec3 P = (p0 * sin((1 - t) * theta) + p1 * sin(t * theta)) / sin(theta);
  return P;
}

#endif // MISC_GLSL
