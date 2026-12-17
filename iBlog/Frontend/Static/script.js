"use strict";

// DevOps learning plan; sprints from contracts/docs/PLAN.md
const ROADMAP = [
  ["0", "Containers", "", "", "Every stack in Docker", ["Multi-stage Dockerfile per language", "Docker Compose: app + Postgres + Redis", "Shrink image size"]],
  ["1", "CI/CD", "", "", "Automated build and test", ["GitHub Actions: lint, test, build", "Image registry, versioning", "Per-language caching"]],
  ["2", "Infra", "", "", "Real services", ["Postgres, Redis, Kafka", "nginx / Envoy, TLS", "Migrations and backups"]],
  ["3", "Kubernetes", "", "", "Orchestration", ["Deployment, Service, Ingress", "Helm charts", "Autoscaling, rolling updates"]],
  ["4", "Observability", "", "", "See and understand", ["OpenTelemetry traces", "Prometheus + Grafana", "Logs and alerts"]],
  ["5", "IaC & security", "", "", "Reproducible infra", ["Terraform", "Secret management", "Image and dependency scanning"]],
];

const SPRINTS = [
  ["0", "contracts + platform"],
  ["1–2", "identity"],
  ["3–4", "content + publication"],
  ["5", "media"],
  ["6–7", "engagement + social"],
  ["8", "notification"],
  ["9", "moderation"],
  ["10", "analytics"],
  ["11", "importer"],
];

const KPIS = [
  ["Image size", "MB", "How heavy the Docker image is"],
  ["Build time", "s", "In CI, cold and with cache"],
  ["Startup time", "ms", "How fast the container comes up"],
  ["Memory", "MB", "RAM idle and under load"],
  ["Latency p95", "ms", "Response time under the same load"],
  ["Throughput", "req/s", "Load one instance can take"],
];

const $ = (s) => document.querySelector(s);
const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;
document.documentElement.classList.add("js");
$("#year").textContent = new Date().getFullYear();

// theme
$("#theme").addEventListener("click", () => {
  const dark = document.documentElement.classList.toggle("dark");
  try { localStorage.setItem("theme", dark ? "dark" : "light"); } catch (_) {}
});

// mobile menu
const nav = $(".nav");
$("#menu").addEventListener("click", (e) => {
  const open = nav.classList.toggle("open");
  e.currentTarget.setAttribute("aria-expanded", String(open));
});
nav.addEventListener("click", (e) => {
  if (e.target.tagName === "A") nav.classList.remove("open");
});

// roadmap
const badge = { now: "now", next: "next" };
$("#timeline").innerHTML = ROADMAP.map(
  ([n, title, when, state, goal, items]) => `
  <li class="step reveal ${state}">
    <span class="node" aria-hidden="true">${n}</span>
    <div class="step-card">
      <p class="tile-head"><span class="idx">Stage ${n}</span><span>${when}</span>${state ? `<span class="badge">${badge[state]}</span>` : ""}</p>
      <div class="tile-body">
        <h3>${title}</h3>
        <p class="goal">${goal}</p>
        <ul>${items.map((i) => `<li>${i}</li>`).join("")}</ul>
      </div>
    </div>
  </li>`,
).join("");

// sprints (all done per PLAN.md progress)
$("#sprints").innerHTML = SPRINTS.map(
  ([n, what]) => `<div class="sprint reveal"><span class="mono">Sprint ${n}</span><b>${what}</b><i aria-label="done">✓</i></div>`,
).join("");

// comparison metrics
$("#kpis").innerHTML = KPIS.map(
  ([k, unit, d]) => `<div class="person reveal"><b>${k}</b><span>${unit}</span><p>${d}</p></div>`,
).join("");

// rotating headline word
const words = ["in depth", "hands-on", "in 8 languages", "in the open"];
if (!reduce) {
  const el = $("#rotate");
  let w = 0;
  setInterval(() => {
    el.classList.add("out");
    setTimeout(() => {
      w = (w + 1) % words.length;
      el.textContent = words[w];
      el.classList.remove("out");
    }, 350);
  }, 2600);
}

function countUp(el) {
  const to = Number(el.dataset.count);
  const fmt = (n) => n.toLocaleString("en-US").replace(/,/g, " ");
  if (reduce) return (el.textContent = fmt(to));
  const start = performance.now();
  const step = (t) => {
    const p = Math.min(1, (t - start) / 1200);
    el.textContent = fmt(Math.round(to * (1 - (1 - p) ** 3)));
    if (p < 1) requestAnimationFrame(step);
  };
  requestAnimationFrame(step);
}

function fillProgress() {
  $("#fill").style.width = "100%";
  $("#pct").textContent = `${SPRINTS.length}/${SPRINTS.length} done`;
}

// reveal on scroll
const io = new IntersectionObserver(
  (entries) => {
    for (const e of entries) {
      if (!e.isIntersecting) continue;
      e.target.classList.add("in");
      e.target.querySelectorAll("[data-count]").forEach(countUp);
      if (e.target.classList.contains("progress")) fillProgress();
      io.unobserve(e.target);
    }
  },
  { threshold: 0.15 },
);
document.querySelectorAll(".reveal").forEach((el, i) => {
  el.style.transitionDelay = `${(i % 4) * 70}ms`;
  io.observe(el);
});

// active nav link
const links = [...document.querySelectorAll(".nav a")];
const spy = new IntersectionObserver(
  (entries) => {
    for (const e of entries) {
      if (e.isIntersecting) links.forEach((a) => a.classList.toggle("active", a.hash === `#${e.target.id}`));
    }
  },
  { rootMargin: "-45% 0px -50% 0px" },
);
document.querySelectorAll("main section[id]").forEach((s) => spy.observe(s));

