---
id: FEATURE-000001
title: System/EventHandler Split
status: Done
assignee: []
created_date: '2026-12-22T06:45:44Z'
updated_date: '2026-12-22T07:56:06Z'
field_updated_at:
  status: '2026-12-22T07:56:06.163Z'
  content: '2026-12-22T06:47:57.262Z'
labels: []
dependencies: []
ordinal: 1000
workflow_history:
  - at: '2026-12-22T06:45:44Z'
    status: To Do
  - at: '2026-12-22T06:45:57Z'
    from: To Do
    status: In Progress
  - at: '2026-12-22T07:56:06Z'
    from: In Progress
    status: Done
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
After this split:
 * EventHandler modules will contain the logic for handling a single event. They will closely resemble the Core ECS System construction.
 * System modules will contain a collection of EventHandler modules, which will be triggered when the system is triggered.
<!-- SECTION:DESCRIPTION:END -->
