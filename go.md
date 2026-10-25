# Jarvis Ecosystem: Human Tasks vs. AI-Driven Projects

To build this local "Jarvis" system effectively, the workflow is split into physical/manual tasks that require your hands or hardware access, and software/configuration projects that an AI assistant can write, code, and troubleshoot for you.

---

## Part 1: Things You Should Do (Manual & Physical Tasks)

These tasks involve physical hardware assembly, credential generation, device mounting, and physical configuration that an AI cannot perform remotely.

### 1. Hardware Assembly & Placement
* [ ] **Mount the NUC & Cameras:** Physically set up your Intel NUC, plug in the USB camera, position it to cover your target area, and mount/connect your doorbells (Nest and Philips).
* [ ] **Assemble & Power ESP32 Nodes:** Plug your ESP32 board(s) into power (USB chargers or battery packs) and place them in the initial test room.
* [ ] **Mobile Device Prep:** Install the Home Assistant Companion App on your mobile device and grant location, Bluetooth, and background sensor permissions.

### 2. Cloud Developer Consoles & Credentials
* [ ] **Google Nest API Setup:** Go to the Google Device Access console, create a project, pay the minor developer fee if required, and link your Nest Doorbell to get your credentials (`client_id`, `client_secret`, project ID).
* [ ] **Wi-Fi & Network Setup:** Ensure your NUC, ESP32 nodes, doorbells, and mobile devices reside on the same local network subnet (or configure mDNS/routing properly so MQTT and Cast work smoothly).

---

## Part 2: Projects You Can Delegate to AI (Software & Code Generation)

You can prompt me or another LLM step-by-step to write the exact configuration files, scripts, and automations for these projects.

### Project 1: Docker & Infrastructure Deployment
* **Objective:** Spin up the core software stack on your Intel NUC using Docker Compose.
* **AI Deliverables:**
  * A complete `docker-compose.yml` file configuring Home Assistant, Mosquitto MQTT, Frigate NVR, and a local LLM container (like Ollama).
  * Environment variable templates and directory structures.

### Project 2: ESP32 BLE Presence Tracking Firmware
* **Objective:** Turn your ESP32 into a room-level beacon scanner.
* **AI Deliverables:**
  * **ESPHome YAML configuration** (or ESPresense setup guide) containing your Wi-Fi credentials, MQTT broker IP, and Bluetooth proxy/beacon tracking parameters for your phone's MAC address or BLE ID.
  * Code to expose room presence sensor entities back to Home Assistant via MQTT.

### Project 3: Frigate NVR Vision & Camera Config
* **Objective:** Get your USB camera and doorbells streaming and detecting people reliably.
* **AI Deliverables:**
  * A customized `config.yml` for Frigate, including stream definitions, RTSP paths for your doorbells/USB camera, object detection parameters, and MQTT broker bindings.
  * Home Assistant notification blueprints that trigger snapshots when a person is detected.

### Project 4: Google Home Cast & Doorbell Announcement Automations
* **Objective:** Route intelligent audio alerts through your Google Home ecosystem.
* **AI Deliverables:**
  * **Home Assistant Yaml Automations / Jinja Templates** that check which room the ESP32 says you are currently in, find the closest Google Home speaker, and cast a text-to-speech announcement (e.g., *"Package delivery at the front door"* via the Nest doorbell).
