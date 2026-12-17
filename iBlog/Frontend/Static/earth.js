// Photoreal Earth on the horizon — static port of Client/react/src/shared/ui/EarthHorizon.tsx (no satellite).
// Atmosphere shader after franky-adl/threejs-earth (MIT). Textures: NASA Blue Marble (public domain).
import {
  AdditiveBlending, AmbientLight, BackSide, Color, DirectionalLight, Group, Mesh, MeshStandardMaterial,
  PerspectiveCamera, RepeatWrapping, Scene, ShaderMaterial, SphereGeometry, SRGBColorSpace, TextureLoader,
  Vector3, WebGLRenderer,
} from "https://cdn.jsdelivr.net/npm/three@0.186.1/build/three.module.js";

const ATMO_VERT = `
varying vec3 vNormal;
varying vec3 eyeVector;
void main() {
  vec4 mvPos = modelViewMatrix * vec4(position, 1.0);
  vNormal = normalize(normalMatrix * normal);
  eyeVector = normalize(mvPos.xyz);
  gl_Position = projectionMatrix * mvPos;
}`;
const ATMO_FRAG = `
varying vec3 vNormal;
varying vec3 eyeVector;
uniform float atmOpacity;
uniform float atmPowFactor;
uniform float atmMultiplier;
void main() {
  float dotP = dot(vNormal, eyeVector);
  float factor = pow(dotP, atmPowFactor) * atmMultiplier;
  vec3 atmColor = vec3(0.35 + dotP / 4.5, 0.35 + dotP / 4.5, 1.0);
  gl_FragColor = vec4(atmColor, atmOpacity) * factor;
}`;

const canvas = document.getElementById("earth");
const badge = document.getElementById("earth-load");
const reduce = matchMedia("(prefers-reduced-motion: reduce)");
const mobile = innerWidth < 768;

let renderer;
try {
  renderer = new WebGLRenderer({ canvas, antialias: true, alpha: true, powerPreference: "low-power" });
} catch {
  badge?.remove();
}

if (renderer) {
  renderer.setClearColor(0x000000, 0);
  renderer.setPixelRatio(Math.min(devicePixelRatio || 1, mobile ? 1.5 : 2));
  renderer.outputColorSpace = SRGBColorSpace;

  const scene = new Scene();
  const camera = new PerspectiveCamera(40, 1, 0.1, 200);
  camera.lookAt(0, 0, -1);

  const sun = new DirectionalLight(0xffffff, 1.7);
  const sunSet = new Vector3(4, -8, -40);
  const sunUp = new Vector3(8, 14, 6);
  let sunMix = 0;
  scene.add(sun, new AmbientLight(0xffffff, 0.03));

  const group = new Group();
  group.position.set(0, -11.5, -14);
  group.rotation.z = (23.5 * Math.PI) / 180;
  group.rotation.x = 0.35;
  scene.add(group);

  const seg = mobile ? 96 : 160;
  const earthMat = new MeshStandardMaterial({ bumpScale: 0.03, metalness: 0.1, emissive: new Color(0xffff88) });
  const earth = new Mesh(new SphereGeometry(10, seg, seg), earthMat);
  const cloudMat = new MeshStandardMaterial({ transparent: true, opacity: 0 });
  const clouds = new Mesh(new SphereGeometry(10.05, seg, seg), cloudMat);
  const atmo = new Mesh(
    new SphereGeometry(12.5, 96, 96),
    new ShaderMaterial({
      vertexShader: ATMO_VERT,
      fragmentShader: ATMO_FRAG,
      uniforms: { atmOpacity: { value: 0.7 }, atmPowFactor: { value: 4.1 }, atmMultiplier: { value: 9.5 } },
      blending: AdditiveBlending,
      side: BackSide,
    }),
  );
  group.add(earth, clouds, atmo);

  // Dark body + halo until textures land, then the surface fades in.
  earthMat.color.setScalar(0);
  clouds.visible = false;
  const cloudOffset = { value: 0 };
  let fading = false;
  let raf = 0;
  const kick = () => {
    if (!raf && !document.hidden) raf = requestAnimationFrame(frame);
  };

  const dir = mobile ? "earth/sm/" : "earth/";
  const loader = new TextureLoader();
  let done = 0;
  const names = ["albedo", "bump", "clouds", "ocean", "lights"];
  Promise.all(
    names.map((n) =>
      loader.loadAsync(`${dir}${n}.jpg`).then((t) => {
        done++;
        if (badge) badge.querySelector("b").textContent = `${Math.round((done / names.length) * 100)}%`;
        return t;
      }),
    ),
  )
    .then(([albedo, bump, cloudTex, ocean, lights]) => {
      albedo.colorSpace = SRGBColorSpace;
      const aniso = Math.min(16, renderer.capabilities.getMaxAnisotropy());
      for (const t of [albedo, bump, cloudTex, ocean, lights]) t.anisotropy = aniso;
      cloudTex.wrapS = RepeatWrapping;
      Object.assign(earthMat, { map: albedo, bumpMap: bump, roughnessMap: ocean, metalnessMap: ocean, emissiveMap: lights });
      earthMat.onBeforeCompile = (shader) => {
        shader.uniforms.tClouds = { value: cloudTex };
        shader.uniforms.uv_xOffset = cloudOffset;
        shader.fragmentShader = shader.fragmentShader
          .replace("#include <common>", "#include <common>\nuniform sampler2D tClouds;\nuniform float uv_xOffset;")
          .replace(
            "#include <roughnessmap_fragment>",
            `float roughnessFactor = roughness;
            #ifdef USE_ROUGHNESSMAP
              vec4 texelRoughness = vec4(1.0) - texture2D(roughnessMap, vRoughnessMapUv);
              roughnessFactor *= clamp(texelRoughness.g, 0.5, 1.0);
            #endif`,
          )
          .replace(
            "#include <emissivemap_fragment>",
            `#ifdef USE_EMISSIVEMAP
              vec4 emissiveColor = texture2D(emissiveMap, vEmissiveMapUv);
              emissiveColor *= 1.0 - smoothstep(-0.02, 0.0, dot(nonPerturbedNormal, directionalLights[0].direction));
              totalEmissiveRadiance *= emissiveColor.rgb;
            #endif
            float cloudsMapValue = texture2D(tClouds, vec2(vMapUv.x - uv_xOffset, vMapUv.y)).r;
            diffuseColor.rgb *= max(1.0 - cloudsMapValue, 0.2);
            float limb = 1.0 - max(dot(nonPerturbedNormal, normalize(vViewPosition)), 0.0);
            diffuseColor.rgb += vec3(0.3, 0.6, 1.0) * pow(limb, 6.0) * 0.6;`,
          );
      };
      earthMat.needsUpdate = true;
      cloudMat.alphaMap = cloudTex;
      cloudMat.needsUpdate = true;
      clouds.visible = true;
      fading = true;
      badge?.remove();
      kick();
    })
    .catch(() => badge?.remove());

  const resize = () => {
    renderer.setSize(innerWidth, innerHeight, false);
    camera.aspect = innerWidth / innerHeight;
    camera.updateProjectionMatrix();
  };

  let spin = 0;
  let last = performance.now();
  function frame(now) {
    raf = 0;
    if (document.hidden) return;
    const still = reduce.matches;
    if (!still) raf = requestAnimationFrame(frame);
    const dt = Math.min((now - last) / 1000, 0.05);
    last = now;
    if (fading) {
      const o = still ? 1 : Math.min(1, cloudMat.opacity + dt / 1.2);
      earthMat.color.setScalar(o);
      earthMat.emissiveIntensity = o;
      cloudMat.opacity = o;
      if (o >= 1) fading = false;
    }
    // light theme: sun up, sets near page end. dark theme: sun rises over first ~1.2 screens.
    const day = !document.documentElement.classList.contains("dark");
    const left = document.documentElement.scrollHeight - innerHeight - scrollY;
    const target = day ? Math.max(0, Math.min(1, left / (innerHeight * 1.2))) : Math.min(1, scrollY / (innerHeight * 1.2));
    sunMix += (target - sunMix) * (still ? 1 : 0.06);
    sun.position.lerpVectors(sunSet, sunUp, 1 - (1 - sunMix) ** 2);
    spin += (scrollY / 1500 - spin) * (still ? 1 : 0.08);
    earth.rotation.y = spin - 1.2;
    cloudOffset.value = (cloudOffset.value + (still ? 0 : dt * 0.004) / (2 * Math.PI)) % 1;
    clouds.rotation.y = earth.rotation.y + cloudOffset.value * 2 * Math.PI;
    renderer.render(scene, camera);
  }

  resize();
  addEventListener("resize", () => { resize(); kick(); });
  addEventListener("scroll", kick, { passive: true });
  document.addEventListener("visibilitychange", kick);
  reduce.addEventListener("change", kick);
  new MutationObserver(kick).observe(document.documentElement, { attributes: true, attributeFilter: ["class"] });
  kick();
}
