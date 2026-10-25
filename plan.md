# Project Specification: Local "Jarvis" Home Assistant System

This document outlines the architecture, hardware integration, and phased setup plan for a localized, context-aware "Jarvis" smart home environment running on a central Intel NUC host.

---

## Technical Architecture Overview

                      ┌───────────────────────────┐
                      │     Intel NUC (Podman)    │
                      │ ┌───────────────────────┐ │
                      │ │     Home Assistant    │ │
                      │ └───────────┬───────────┘ │
                      │             │             │
                      │ ┌───────────┴───────────┐ │
                      │ │ Frigate / Local LLM   │ │
                      │ └───────────▲───────────┘ │
                      └─────────────┼─────────────┘
                                    │
     ┌──────────────────────────────────┼──────────────────────────────────┐
     │ (RTSP / Cloud Stream)            │ (BLE / MQTT Data)                │ (Voice / Ecosystem Integration)
┌────┴────────────────────────┐    ┌────┴──────────────────┐     ┌─────────┴────────────────────────┐
│ Camera Inventory            │    │ ESP32 Nodes           │     │ Mobile & Voice Targets           │
│ • USB / IP Camera (NUC)     │    │ • ESPresense / BLE    │     │ • Mobile Device (Location & BLE) │
│ • Nest Doorbell (Cloud API) │    │ • Local Sensor Hubs   │     │ • Google Home & Home Mini        │
│ • Philips Wi-Fi Doorbell    │    └───────────────────────┘     │   (Voice Cast & Announcements)   │
└─────────────────────────────┘                                  └──────────────────────────────────┘


---

## Hardware Inventory & Roles

### 1. Processing & Core Services
* **Intel NUC:** Primary compute host (Fedora / Running podman). Hosts a bunch of services, Home Assistant Core, Mosquitto MQTT, Frigate NVR, and speech/LLM engines.

* **Mobile Device:** Main portable endpoint. Transmits GPS/geofence data, emits BLE signals for room tracking, and runs the Home Assistant Companion app.

### 2. Presence & Micro-Controller Hardware
* **Primary ESP32 Board:** Moddable node configured with **ESPresense** or **ESPHome + Bermuda BLE** for room-level presence detection.

### 3. Video Inputs & Doorbells
* **Direct USB Camera:** Connected straight to the NUC for zero-latency local object detection and facial identification via **Frigate NVR**.
* **Google Nest Doorbell:** Integrated via the Google Nest Device Access API (Home Assistant integration) for event triggers, motion events, and image notifications.
* **Philips Wi-Fi Doorbell:** Integrated into Home Assistant via local network discovery (e.g., ONVIF/RTSP if supported) or cloud integration to capture motion events and chime triggers.

### 4. Smart Audio & Output Nodes (Non-Invasive Integration)
* **Google Home & Google Home Mini:** Connected via the standard **Google Cast** integration. Act as distributed text-to-speech (TTS) speakers for Jarvis announcements (e.g., *"Person detected at the front door"*), status updates, and music casting without requiring physical or firmware modifications.

---

## Key Tracking & Context Capabilities

### 1. Multi-Layered Presence Engine
* **Macro Presence (Home / Away):** Tracked via mobile GPS geofencing and Wi-Fi client association on the router.
* **Micro Presence (Room-Level Tracking):** The ESP32 scans Bluetooth Low Energy (BLE) signals (RSSI) from your mobile device or smartwatch to determine which room you are in.
* **Visual Verification:** Frigate NVR processes video streams to confirm person presence and run facial recognition models.

### 2. Context-Aware Announcements & Intercom
* Voice alerts selectively target the Google Home speaker closest to your active room (determined by ESP32 BLE distance).
* Doorbells (Nest and Philips) trigger real-time camera overlays on mobile devices or broadcast chime notifications to specific Google Home units based on time of day.

---

## Hardware Expansion Recommendations

| Expansion Hardware | Purpose | Approx. Cost |
| :--- | :--- | :--- |
| **Additional ESP32 Nodes (x2–x4)** | Distributed across additional rooms to enable full-home BLE trilateration. | ~$15 – $25 |
| **Google Coral USB Accelerator** | Offloads visual AI workloads from the NUC CPU for low-latency Frigate object detection. | ~$60 |
| **ESP32-S3 Voice Satellites** | Dedicated local wake-word devices (e.g., Atom Echo or ESP-BOX) for fully offline voice commands. | ~$15 – $40 |
| **BLE Wearable Beacons** | Dedicated keychains or smart bands to maintain room tracking when not carrying a phone. | ~$15 – $30 |

---

## Phased Execution Roadmap

### Phase 1: NUC Foundation & Ecosystem Setup
1. **Podman Infrastructure:** Deploy Home Assistant Core, Mosquitto MQTT Broker, Portainer, and Frigate on the NUC.
2. **Google Home Integration:** Enable the Google Cast integration in Home Assistant to expose Google Home and Google Home Mini units as media players (`media_player.google_home`).
3. **Doorbell Integration:**
   * Configure Google Nest via GCP Device Access Console for event notifications.
   * Add the Philips Wi-Fi Doorbell using its corresponding integration or local RTSP feed.

### Phase 2: User Tracking Engine
1. **ESP32 Deployment:**
   * Flash the ESP32 board with **ESPresense** or **ESPHome**.
   * Link the node to the Mosquitto MQTT broker on the NUC.
   * Bind your phone or wearable BLE ID to track distance parameters.
2. **Visual Detection (Frigate):**
   * Configure continuous video streams for the NUC camera and doorbell feeds.
   * Map object detection events (`person`, `car`, `pet`) to Home Assistant state variables.

### Phase 3: Voice & Automation Logic
1. **Text-to-Speech (TTS):** Set up Piper/Piper-TTS or Google Translate TTS on Home Assistant to cast voice alerts directly to Google Home hardware.
2. **Context Automations:** Build room-aware routines (e.g., routing doorbell press announcements only to the Google Home speaker in the room currently occupied by a user).

---

## Deployment Checklist

- [ ] Intel NUC installed with Podman stack (Home Assistant, MQTT, Frigate)
- [ ] Google Home & Google Home Mini connected via Google Cast
- [ ] Google Nest Doorbell & Philips Wi-Fi Doorbell integrated into Home Assistant
- [ ] ESP32 flashed with ESPresense/ESPHome and reporting RSSI via MQTT
- [ ] NUC USB Camera mounted and configured in Frigate NVR
- [ ] Companion App installed on mobile device with BLE transmitter active
- [ ] Contextual voice announcements verified on Google Home speakers

