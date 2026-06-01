# 🛡️ Epi-Shield Command Platform
> **Geospatial Outbreak Trajectory Explorer & Predictive Dual-Hop Risk Simulator**

---

## 📝 Project Context

### The Problem
Modern municipal health authorities and epidemiologists suffer from a critical lack of real-time, visually intuitive decision systems to track contagion vectors across dense, interwoven metropolitan transit hubs. Standard flat databases fail to model how disease spreads along geographic and administrative boundaries, leading to delayed quarantines and misallocated medical supplies because health networks cannot calculate recursive exposure chains.

### The Proposed Solution
The **Epi-Shield Command Platform** is a premium, cyber-themed graph explorer powered by a high-performance **Neo4j** database backend. By utilizing recursive, force-directed geospatial graph modeling, the platform simulates disease outbreaks in real time. It enables users to dynamically map primary contact corridors (1st-hop) and systemic risk trails (2nd-hop), calculating the exact at-risk populations in affected zones based on municipal transit routes.

### Intended Users
* 🔬 **Epidemiologists & Biostatisticians** analyzing disease propagation velocity.
* 🏛️ **Municipal Policy Directors** planning targeted lockdown/containment zones.
* 🚨 **Emergency Response Teams** deploying vaccine and healthcare resources.

---

## 🚀 Key Features

* 📊 **Live Dynamic Force-Directed Graph:** Built on an advanced interactive canvas featuring physics-based node repulsion and spring attraction forces.
* 🧪 **Dual-Hop Trajectory Simulator:** Traces first-hop (primary transit links) and second-hop (systemic systemic routes) vectors automatically from any designated "Patient Zero" zone.
* ⚡ **Live Neo4j Syncing:** Synchronizes directly with Neo4j Desktop or Server databases to execute sub-millisecond Cypher queries.
* 💾 **JSON Data Instance Backups:** Export full database graph dumps to the clipboard for backup and restore capability.
* 🔑 **Epishield Vitals Gateway:** Encrypted-theme gateway authentication to protect core command portals.

---

## 🛠️ Technical Stack & Architecture

* **Framework:** Flutter (Web, Desktop, Mobile ready)
* **Database:** Neo4j Graph Database via `dart_neo4j` (Bolt Protocol)
* **State Management:** Provider Architecture
* **Design Philosophy:** Clean Architecture (separated into Presentation, Domain, and Data layers)
* **Theme Aesthetics:** High-fidelity cyberpunk dark-mode with neon teal, amber, and alert-red indicators.

---

## 🚀 Getting Started

### 1. Configure Neo4j
Ensure your Neo4j database instance is running and access credentials are configured. By default, the application connects to:
* **URI:** `bolt://127.0.0.1:7687`
* **Username:** `neo4j`
* **Password:** `Password123`

### 2. Launch the Web/Desktop App
Install Flutter dependencies and run the application:
```bash
flutter pub get
flutter run -d chrome  # Run as a high-performance Web App
# OR
flutter run            # Run as a native Desktop App
```

### 3. Gateway Login Access
Access the platform secure protocol using:
* **Username:** `epidemic_admin`
* **Password:** `secure_gateway_2026`
*(An auto-fill demo bypass button is provided on the portal screen)*
