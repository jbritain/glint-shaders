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
#include "/lib/common.glsl"

#ifdef vsh
out vec2 texcoord;

void main() {
  gl_Position = ftransform();
  texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
}
#endif

// ==============================================================================================

#ifdef fsh

#include "/lib/material/material.glsl"
#include "/lib/lighting/brdf.glsl"
#include "/lib/atmosphere/sky.glsl"
#include "/lib/lighting/screenSpaceReflections.glsl"
#include "/lib/lighting/shadows.glsl"
#include "/lib/water/waterFog.glsl"
#include "/lib/water/waveNormals.glsl"
#include "/lib/util/dither.glsl"
#include "/lib/atmosphere/atmosphericFog.glsl"
#include "/lib/atmosphere/volumetricFog.glsl"
#include "/lib/lighting/cloudShadows.glsl"
#include "/lib/util/screenSpaceRayTrace.glsl"

in vec2 texcoord;

/* RENDERTARGETS: 0 */

layout(location = 0) out vec4 color;

void main() {
  vec3 noise = blueNoise(gl_FragCoord.xy, frameCounter);

  color = texture(colortex0, texcoord);

  bool inWater = isEyeInWater == 1;

  float translucentDepth = texture(depthtex0, texcoord).r;
  vec3 translucentViewPos = screenSpaceToViewSpace(
    vec3(texcoord, translucentDepth)
  );

  vec3 viewDir = normalize(translucentViewPos);
  vec3 translucentFeetPlayerPos = transformView(
    translucentViewPos,
    gbufferModelViewInverse
  );

  float opaqueDepth = texture(depthtex2, texcoord).r;

  #ifdef VOXY
  bool isVoxy = texture(vxDepthTexTrans, texcoord).r != 1.0;

  #else
  bool isVoxy = false;
  #endif

  if (
    translucentDepth == opaqueDepth
    #ifdef VOXY
     &&
    texture(vxDepthTexTrans, texcoord).r ==
      texture(vxDepthTexOpaque, texcoord).r
    #endif
  ) {
    if (inWater) {
      color.rgb = getWaterFog(color.rgb, vec3(0.0), translucentFeetPlayerPos);
    }
    color.rgb = max(vec3(0.0), color.rgb);
    return;
  }

  Material material;
  Gbuffer gbuffer;
  vec4 translucents = texture(colortex6, texcoord);
  #ifdef VOXY

  if(isVoxy){
    opaqueDepth = viewSpaceToScreenSpace(screenSpaceToViewSpace(texture(vxDepthTexOpaque, texcoord).r, vxProjInv));
  }

  if (isVoxy && translucents.a == 0) {
    translucents = texture(colortex29, texcoord);
    material = unpackMaterial(texture(colortex31, texcoord).rg);
    gbuffer = unpackGbuffer(texture(colortex30, texcoord).rgb);

  } else {
    translucents = texture(colortex6, texcoord);
    material = unpackMaterial(texture(colortex2, texcoord).rg);
    gbuffer = unpackGbuffer(texture(colortex1, texcoord).rgb);
  }
  #else

  material = unpackMaterial(texture(colortex2, texcoord).rg);
  gbuffer = unpackGbuffer(texture(colortex1, texcoord).rgb);
  #endif

  bool isWater = materialIsWater(material.id);
  if (isWater) {
    gbuffer.surfaceNormal = getWaterParallaxNormal(
      translucentFeetPlayerPos,
      gbuffer.geometryNormal,
      bayer8(gl_FragCoord.xy),
      1.0
    );
    
    // float mixFactor = smoothstep(200.0, 500.0, length(translucentFeetPlayerPos.xz));
    // gbuffer.surfaceNormal = normalize(slerp(gbuffer.surfaceNormal, gbuffer.geometryNormal, mixFactor));
    // material.roughness = sqrt(mix(pow2(material.roughness), pow2(waterRoughness), mixFactor));
  }

  vec3 viewGeometryNormal = mat3(gbufferModelView) * gbuffer.geometryNormal;
  vec3 viewSurfaceNormal = mat3(gbufferModelView) * gbuffer.surfaceNormal;

  vec3 opaqueViewPos = screenSpaceToViewSpace(vec3(texcoord, opaqueDepth));

  // REFRACTION
  float refractedRayLength = distance(translucentViewPos, opaqueViewPos);
  float sqrf0 = sqrt(material.f0.r);
  float ior = (1.0 + sqrf0) / (1.0 - sqrf0);
  if (!inWater) {
    ior = 1.0 / ior;
  }
  #if REFRACTION_NORMAL_HACK > 0
  vec3 refractionNormal =
    ior < 1.0
      ? viewGeometryNormal - viewSurfaceNormal
      : viewSurfaceNormal;
  #if REFRACTION_NORMAL_HACK == 1
  refractionNormal = mix(viewSurfaceNormal, refractionNormal, smoothstep(0.2, 0.8, clamp01(dot(viewSurfaceNormal, vec3(0.0, 1.0, 0.0)))));
  #endif
  #else
  vec3 refractionNormal = viewSurfaceNormal;
  #endif

  #ifdef ROUGH_REFRACTION
  if (material.roughness > 0.01) {
    mat3 tbn = generateTBN(refractionNormal);
    vec3 tangentViewDir = normalize(-viewDir * tbn);
    refractionNormal =
      tbn * SampleVNDFGGX(tangentViewDir, vec2(material.roughness), noise.xy);
  }

  #endif
  vec3 refractedDir = refract(viewDir, refractionNormal, ior);

  #ifdef NEWTON_REFRACTION
  vec3 refractedPos;
  // https://jcgt.org/published/0015/01/03/
  
  vec2 sampleCoord = texcoord;
  float sampleDepth;
  vec3 refractedViewPos = opaqueViewPos;
  for(int i = 0; i < 4; i++){
    sampleDepth = texture(depthtex1, sampleCoord).r;
    vec3 sampleNormal = mat3(gbufferModelView) * unpackGbuffer(texture(colortex1, sampleCoord).rgb).geometryNormal;
    vec3 samplePos = screenSpaceToViewSpace(vec3(sampleCoord, sampleDepth));
    refractedViewPos = intersectPlane(translucentViewPos, refractedDir, sampleNormal, samplePos);
    refractedPos = viewSpaceToScreenSpace(refractedViewPos);
    sampleCoord = refractedPos.xy;
  }

    if(sampleDepth >= translucentDepth){
      opaqueViewPos = refractedViewPos;
    } else {
      refractedPos = vec3(-1);
    }

  refractedRayLength = distance(refractedViewPos, translucentViewPos);

  #else

  opaqueViewPos = translucentViewPos + refractedDir * refractedRayLength;
  vec3 refractedPos = viewSpaceToScreenSpace(opaqueViewPos);
  #endif
  
  float refractedDepth = texture(depthtex1, refractedPos.xy).r;
  if (clamp01(refractedPos) == refractedPos && refractedDepth != 1.0) {
    if (refractedDepth > translucentDepth) {


      //   // dispersion
      // float dispersionStrength = clamp(refractedRayLength / 5000.0, 0.0, 0.1);
      // vec2 refractionDirScreen = normalize(texcoord - refractedPos.xy);

      // color.r = texture(colortex0, refractedPos.xy - refractionDirScreen * dispersionStrength).r; // red light refracts a bit less
      // color.g = texture(colortex0, refractedPos.xy).g;
      // color.b = texture(colortex0, refractedPos.xy + refractionDirScreen * dispersionStrength).b; // blue light refracts a bit more

      color = texture(colortex0, refractedPos.xy);
  
    }
  } else if (inWater || !isWater) {
    vec3 skyDir = mat3(gbufferModelViewInverse) * refractedDir;
    vec3 sky = getSky(skyDir, false);
    #ifdef WORLD_OVERWORLD
    vec4 clouds = texture(skyCloudMapTex, encodeUnitVector(skyDir));
    sky = fma(sky, vec3(clouds.a), clouds.rgb);
    #endif
    // vec4 fog = analyticalFog(translucentFeetPlayerPos, skyDir);
    // sky = fma(sky, vec3(fog.a), fog.rgb);
    color.rgb = sky * gbuffer.lightmap.y;
  }



  vec3 opaqueFeetPlayerPos = transformView(
    opaqueViewPos,
    gbufferModelViewInverse
  );

  #ifdef MULTIPLICATIVE_TRANSLUCENTS
  if (!isWater) {
    color.rgb *= material.albedo;
  }
  #endif

  // TRANSLUCENT BLENDING
  color.rgb = mix(color.rgb, translucents.rgb, translucents.a);

  if (isWater && !inWater) {
    color.rgb = getWaterFog(
      color.rgb,
      translucentFeetPlayerPos,
      opaqueFeetPlayerPos
    );
  }

  // TRANSLUCENT SHADING
  float hitLength;
  vec3 indirectSpecular = getSSR(
    translucentViewPos,
    gbuffer,
    material,
    depthtex0,
    hitLength
  );

  vec3 f = fresnelRoughness(material, dot(-viewDir, viewSurfaceNormal));
  if (refractedDir == vec3(0.0)) {
    f = vec3(1.0);
  }

  // the blend here is incorrectly applying fresnel to the direct diffuse
  // on the surface
  // however, it looks fine, and translucents like this aren't physically accurate anyway
  if (material.roughness <= ROUGH_SSR_THRESHOLD) {
    color.rgb = mix(color.rgb, indirectSpecular, f);
  }
  #ifndef WORLD_THE_NETHER

  float shadow = getShadowFast(
    translucentFeetPlayerPos,
    gbuffer.surfaceNormal,
    gbuffer.lightmap.y
  );
  shadow *= 1.0 - step(0.01, hitLength);

  float cloudShadow = getCloudShadow(translucentFeetPlayerPos);

  vec3 specularHighlight =
    specularBRDF(
      material,
      viewSurfaceNormal,
      viewGeometryNormal,
      translucentViewPos
    ) *
    shadow *
    cloudShadow;
  color.rgb += specularHighlight * sunlightColor;

  #endif

  if (isWater && inWater) {
    color.rgb = getWaterFog(color.rgb, vec3(0.0), translucentFeetPlayerPos);
  }

  color.rgb = max(vec3(0.0), color.rgb);

}

#endif
