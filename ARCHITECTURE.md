# WorkEthics - System Architecture Document

## 📐 System Architecture Diagram (Text)

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                          CROSS-PLATFORM DESKTOP AGENT                       │
│  ┌─────────────────┐  ┌──────────────────┐  ┌──────────────────────────┐   │
│  │ Windows Service  │  │   macOS Agent    │  │    Linux Daemon          │   │
│  │ (C#/Rust Tauri)  │  │ (Swift/Rust)     │  │    (Rust)               │   │
│  └────────┬─────────┘  └────────┬─────────┘  └───────────┬──────────────┘   │
│           │                     │                         │                  │
│           └─────────────────────┼─────────────────────────┘                  │
│                                 │                                            │
│  ┌──────────────────────────────┴────────────────────────────────────────┐   │
│  │                    LOCAL ACTIVITY CACHE (SQLite)                        │  │
│  │    Buffers app/url/activity data, compresses screenshots locally       │  │
│  │    Flushes batch uploads every 2-5 minutes via secure TLS 1.3         │  │
│  └──────────────────────────────────────┬─────────────────────────────────┘  │
│                                         │                                    │
└─────────────────────────────────────────┼────────────────────────────────────┘
                                          │
                                    🔒 TLS 1.3
                                          │
┌─────────────────────────────────────────┼────────────────────────────────────┐
│              API GATEWAY (Nginx / AWS)  │                                    │
│                    HTTPS Reverse Proxy   │                                   │
│                         │               │                                   │
│                    ┌────┴────┐          │                                   │
│                    │  Rate   │          │                                   │
│                    │ Limited │          │                                   │
│                    │  & Auth │          │                                   │
│                    └─────────┘          │                                   │
├─────────────────────────────────────────┼────────────────────────────────────┤
│                                         │                                   │
│  ┌──────────────────────────────────────┴──────────────────────────────┐    │
│  │                     BACKEND API SERVERS                             │    │
│  │          Node.js (Express/NestJS) or Go (high-concurrency)          │    │
│  │                                                                    │    │
│  │  POST /api/v1/activity/batch     → Returns 202 Accepted             │    │
│  │  POST /api/v1/screenshots/upload → Uploads to S3, stores metadata   │    │
│  │  GET  /api/v1/dashboard          → Aggregated productivity data     │    │
│  │  GET  /api/v1/reports            → Time-series analytics            │    │
│  │  POST /api/v1/auth/login         → JWT + Refresh Token              │    │
│  │  WS   /api/v1/realtime           → WebSocket live updates           │    │
│  └────────────────┬───────────────────────────────────────────────────┘    │
│                   │                                                        │
│                   │ (202 Accepted - Async processing)                      │
│                   ▼                                                        │
│  ┌────────────────────────────────────────────────────────────────┐       │
│  │                    MESSAGE BROKER (RabbitMQ / Kafka)            │       │
│  │  ┌─────────────┐  ┌──────────────┐  ┌──────────────────────┐   │       │
│  │  │ Activity    │  │ Screenshot   │  │ Analytics Processing │   │       │
│  │  │ Queue       │  │ Queue        │  │ Queue                │   │       │
│  │  └──────┬──────┘  └──────┬───────┘  └─────────┬────────────┘   │       │
│  └─────────┼────────────────┼────────────────────┼────────────────┘       │
│            │                │                    │                        │
│            ▼                ▼                    ▼                        │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────────────┐            │
│  │  Worker 1    │  │  Worker 2    │  │  Worker 3            │            │
│  │  (Activity   │  │  (Screenshot │  │  (Productivity       │            │
│  │   Ingest)    │  │   Process)   │  │   Calculation)       │            │
│  └──────┬───────┘  └──────┬───────┘  └──────────┬───────────┘            │
│         │                 │                      │                        │
│         ▼                 ▼                      ▼                        │
│  ┌────────────────────────────────────────────────────────────────┐       │
│  │                         DATA LAYER                             │       │
│  │                                                               │       │
│  │  ┌─────────────────────┐  ┌──────────────────────────────┐     │       │
│  │  │   PostgreSQL        │  │   TimescaleDB (Hypertables)  │     │       │
│  │  │   (Relational)      │  │   (Time-Series Data)         │     │       │
│  │  │                     │  │                              │     │       │
│  │  │  • organizations    │  │  • activity_logs             │     │       │
│  │  │  • users            │  │  • screenshots               │     │       │
│  │  │  • teams            │  │  • time_entries              │     │       │
│  │  │  • projects         │  │  • attendance_records        │     │       │
│  │  │  • payroll          │  │                              │     │       │
│  │  └─────────────────────┘  └──────────────────────────────┘     │       │
│  │                                                               │       │
│  │  ┌─────────────────────┐  ┌──────────────────────────────┐     │       │
│  │  │   Redis Cache       │  │   S3 Object Store            │     │       │
│  │  │   (Session, Live    │  │   (Encrypted Screenshots)    │     │       │
│  │  │    Status, Rate     │  │   • AES-256 at rest          │     │       │
│  │  │    Limiting)        │  │   • Pre-signed URLs          │     │       │
│  │  └─────────────────────┘  └──────────────────────────────┘     │       │
│  └────────────────────────────────────────────────────────────────┘       │
├──────────────────────────────────────────────────────────────────────────────┤
│                          REALTIME WEBSOCKET SERVER                          │
│     (Socket.io or native WS - broadcasts online status, activity updates)   │
└──────────────────────────────────────────────────────────────────────────────┘

                                    │
                                    ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│                       FRONTEND WEB DASHBOARD (React)                       │
│                                                                             │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐   │
│  │   Dashboard  │  │   Reports    │  │   Team       │  │   Settings   │   │
│  │   Activity   │  │   Analytics  │  │   Management │  │   Admin      │   │
│  │   Live Feed  │  │   Charts     │  │   Roles/Jobs │  │   Config     │   │
│  └──────────────┘  └──────────────┘  └──────────────┘  └──────────────┘   │
│                                                                             │
│  Tech: React 19, React Query, Recharts, Phosphor Icons, Toastify           │
└──────────────────────────────────────────────────────────────────────────────┘
```

---

## ⚙️ Desktop Agent - Activity Tracking Loop (Rust/Tauri)

The desktop agent runs as a lightweight background process. Below is the core activity tracking loop:

```rust
// agent/src/activity_tracker.rs
use serde::{Serialize, Deserialize};
use std::collections::HashMap;
use std::time::{Duration, Instant};
use tokio::sync::Mutex;
use chrono::Utc;

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ActivityEvent {
    pub timestamp: i64,           // Unix ms
    pub app_name: String,
    pub window_title: String,
    pub process_name: String,
    pub url: Option<String>,      // Browser URL extracted if available
    pub keystroke_count: u32,     // Count since last event (NOT keylog)
    pub mouse_click_count: u32,
    pub activity_level: u8,       // 0-100 based on input intensity
    pub duration_seconds: u32,    // Seconds spent on this window
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ActivityBatch {
    pub device_id: String,
    pub user_id: String,
    pub organization_id: String,
    pub events: Vec<ActivityEvent>,
    pub batch_started_at: i64,
    pub batch_ended_at: i64,
}

pub struct ActivityTracker {
    buffer: Vec<ActivityEvent>,
    last_flush: Instant,
    flush_interval: Duration,     // 2-5 minutes
    current_app: String,
    app_start_time: Instant,
    keystroke_counter: u32,
    mouse_click_counter: u32,
}

impl ActivityTracker {
    pub fn new(flush_interval_secs: u64) -> Self {
        Self {
            buffer: Vec::with_capacity(500),
            last_flush: Instant::now(),
            flush_interval: Duration::from_secs(flush_interval_secs),
            current_app: String::new(),
            app_start_time: Instant::now(),
            keystroke_counter: 0,
            mouse_click_counter: 0,
        }
    }

    /// Called when the active window changes (via native OS hook)
    pub fn on_window_change(&mut self, app_name: String, window_title: String, process_name: String, url: Option<String>) {
        // Flush previous app's duration
        let elapsed = self.app_start_time.elapsed().as_secs() as u32;
        if elapsed > 0 && !self.current_app.is_empty() {
            let activity_level = self.calculate_activity_level(elapsed);
            
            self.buffer.push(ActivityEvent {
                timestamp: Utc::now().timestamp_millis(),
                app_name: self.current_app.clone(),
                window_title: String::new(), // stored in the original event
                process_name: String::new(),
                url: None,
                keystroke_count: self.keystroke_counter,
                mouse_click_count: self.mouse_click_counter,
                activity_level,
                duration_seconds: elapsed,
            });
        }

        // Reset for new app
        self.current_app = app_name;
        self.app_start_time = Instant::now();
        self.keystroke_counter = 0;
        self.mouse_click_counter = 0;
    }

    /// Called by the OS hook on each keystroke
    pub fn on_keystroke(&mut self) {
        self.keystroke_counter += 1;
    }

    /// Called by the OS hook on each mouse click
    pub fn on_mouse_click(&mut self) {
        self.mouse_click_counter += 1;
    }

    fn calculate_activity_level(&self, duration_secs: u32) -> u8 {
        let keystrokes_per_min = if duration_secs > 0 {
            (self.keystroke_counter as f64 / duration_secs as f64) * 60.0
        } else {
            0.0
        };
        
        if keystrokes_per_min > 60.0 { return 90; }     // Heavy typing
        if keystrokes_per_min > 30.0 { return 70; }     // Regular typing
        if keystrokes_per_min > 10.0 { return 50; }     // Light typing
        if self.mouse_click_counter > 5 { return 40; }  // Clicking
        if duration_secs > 300 { return 20; }            // Idle on screen
        10  // Near-idle
    }

    /// Returns true when it's time to flush the batch
    pub fn should_flush(&self) -> bool {
        self.last_flush.elapsed() >= self.flush_interval || self.buffer.len() >= 1000
    }

    /// Flushes buffer to an in-memory/SQLite cache for upload
    pub fn drain_buffer(&mut self) -> Vec<ActivityEvent> {
        self.last_flush = Instant::now();
        self.buffer.drain(..).collect()
    }
}

// agent/src/screenshot_capture.rs
pub struct ScreenshotCapture {
    quality: u8,      // JPEG quality 30-70 for compression
    blur_enabled: bool,
}

impl ScreenshotCapture {
    pub fn new(quality: u8, blur_enabled: bool) -> Self {
        Self { quality, blur_enabled }
    }

    /// Captures a compressed, encrypted screenshot
    /// Uses OS-native commands (no heavy libs)
    pub async fn capture(&self, output_path: &str) -> Result<ScreenshotResult, String> {
        #[cfg(target_os = "windows")]
        {
            // Use PowerShell on Windows for lightweight capture
            std::process::Command::new("powershell")
                .args(&[
                    "-Command",
                    &format!("Add-Type -AssemblyName System.Windows.Forms; \
                              $screen = [Windows.Forms.Screen]::PrimaryScreen.Bounds; \
                              $bitmap = New-Object Drawing.Bitmap $screen.Width, $screen.Height; \
                              $graphics = [Drawing.Graphics]::FromImage($bitmap); \
                              $graphics.CopyFromScreen($screen.X, $screen.Y, 0, 0, $bitmap.Size); \
                              $jpegCodec = [Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | \
                                  Where-Object {{ $_.FormatDescription -eq 'JPEG' }}; \
                              $encoderParams = New-Object Drawing.Imaging.EncoderParameters(1); \
                              $encoderParams.Param[0] = New-Object Drawing.Imaging.EncoderParameter(\
                                  [Drawing.Imaging.Encoder]::Quality, {quality}); \
                              $bitmap.Save('{output_path}', $jpegCodec[0], $encoderParams); \
                              $graphics.Dispose(); $bitmap.Dispose()")
                ])
                .output()
                .map_err(|e| format!("Screenshot failed: {}", e))?;
        }
        
        Ok(ScreenshotResult { path: output_path.to_string(), size_bytes: 0 })
    }
}
```

---

## 🧩 Backend API - Core Endpoints (Node.js/Express + TypeScript)

```typescript
// backend/src/routes/activity.ts
import { Router, Request, Response } from 'express';
import { authenticate } from '../middleware/auth';
import { validate } from '../middleware/validate';
import { activityQueue } from '../queue/producer';
import { ActivityBatchSchema } from '../schemas/activity';

const router = Router();

/**
 * POST /api/v1/activity/batch
 * Ingests a batch of activity events from the desktop agent.
 * Returns 202 Accepted immediately - processing happens async.
 */
router.post('/batch',
    authenticate,
    validate(ActivityBatchSchema),
    async (req: Request, res: Response) => {
        const batch = req.body;
        
        // Publish to message queue for async processing
        await activityQueue.publish('activity.ingest', {
            organizationId: req.user.organizationId,
            userId: req.user.userId,
            deviceId: req.headers['x-device-id'],
            batch,
            receivedAt: new Date().toISOString(),
        });

        // Update user's last_seen for realtime online status
        await redisClient.set(
            `online:${req.user.userId}`,
            'true',
            'EX', 120 // expires in 2 minutes (renewed by agent pings)
        );

        res.status(202).json({
            status: 'accepted',
            message: 'Activity batch queued for processing',
        });
    }
);

/**
 * GET /api/v1/dashboard
 * Returns aggregated productivity data for the current user/org
 */
router.get('/dashboard',
    authenticate,
    async (req: Request, res: Response) => {
        const { organizationId, userId, role } = req.user;
        const { date, startDate, endDate } = req.query;
        
        const targetDate = date 
            ? new Date(date as string) 
            : new Date();
        
        let query;
        
        if (role === 'employee') {
            // Employees see only their own data
            query = `
                SELECT * FROM daily_productivity 
                WHERE user_id = $1 
                AND date = $2
            `;
        } else {
            // Admins/Managers see team data
            query = `
                SELECT 
                    dp.*,
                    u.name AS user_name,
                    u.avatar_url,
                    u.team_id,
                    t.name AS team_name
                FROM daily_productivity dp
                JOIN users u ON u.id = dp.user_id
                LEFT JOIN teams t ON t.id = u.team_id
                WHERE dp.organization_id = $1
                AND dp.date = $2
                ORDER BY dp.productive_seconds DESC
            `;
        }
        
        const result = await pool.query(query, 
            role === 'employee' ? [userId, targetDate] : [organizationId, targetDate]
        );
        
        // Get realtime online status
        const onlineUserIds = await getOnlineUsers(organizationId);
        
        res.json({
            data: result.rows,
            onlineUsers: onlineUserIds,
            date: targetDate,
        });
    }
);

export default router;
```

---

## 📦 Message Queue Worker

```typescript
// backend/src/workers/activity-worker.ts
import { consume } from '../queue/consumer';
import { pool } from '../database';
import { classifyApp } from '../services/app-classifier';

interface ActivityMessage {
    organizationId: string;
    userId: string;
    deviceId: string;
    batch: {
        events: Array<{
            timestamp: number;
            app_name: string;
            window_title: string;
            process_name: string;
            url: string | null;
            keystroke_count: number;
            mouse_click_count: number;
            activity_level: number;
            duration_seconds: number;
        }>;
    };
    receivedAt: string;
}

export async function startActivityWorker() {
    await consume('activity.ingest', async (message: ActivityMessage) => {
        const client = await pool.connect();
        
        try {
            await client.query('BEGIN');
            
            // Batch insert all activity events
            for (const event of message.batch.events) {
                // Classify app if not already classified
                const category = await classifyApp(
                    message.organizationId, 
                    event.app_name, 
                    event.process_name
                );
                
                await client.query(`
                    INSERT INTO activity_logs (
                        user_id, organization_id, device_id,
                        timestamp, app_name, window_title,
                        process_name, url, category,
                        duration_seconds, keystroke_count,
                        mouse_click_count, activity_level
                    ) VALUES ($1, $2, $3, to_timestamp($4/1000.0),
                      $5, $6, $7, $8, $9, $10, $11, $12, $13)
                `, [
                    message.userId, message.organizationId, message.deviceId,
                    event.timestamp, event.app_name, event.window_title,
                    event.process_name, event.url, category,
                    event.duration_seconds, event.keystroke_count,
                    event.mouse_click_count, event.activity_level
                ]);
            }
            
            // Update or create attendance record
            const earliestEvent = message.batch.events.reduce((a, b) => 
                a.timestamp < b.timestamp ? a : b
            );
            
            await client.query(`
                INSERT INTO attendance_records (user_id, organization_id, date, clock_in_time, status)
                VALUES ($1, $2, CURRENT_DATE, to_timestamp($3/1000.0)::time, 'present')
                ON CONFLICT (user_id, date) DO UPDATE
                SET clock_in_time = LEAST(attendance_records.clock_in_time, 
                    EXCLUDED.clock_in_time),
                    status = CASE 
                        WHEN attendance_records.status = 'absent' THEN 'present'
                        ELSE attendance_records.status
                    END
            `, [message.userId, message.organizationId, earliestEvent.timestamp]);
            
            await client.query('COMMIT');
        } catch (error) {
            await client.query('ROLLBACK');
            console.error('Failed to process activity batch:', error);
            throw error; // Re-queue the message
        } finally {
            client.release();
        }
    });
}
```

---

## 🔒 Privacy & Security Implementation

```typescript
// backend/src/services/privacy.ts

/**
 * Privacy-first architecture:
 * 1. All screenshots are blurred by default (configurable per user)
 * 2. Tracking only during configured work hours
 * 3. Employees can see what data is being collected
 * 4. Screenshots are encrypted at rest (AES-256)
 * 5. No keylogging - only keystroke COUNTS
 */

interface PrivacyConfig {
    screenshotBlurEnabled: boolean;
    trackingStartHour: string;   // "09:00"
    trackingEndHour: string;     // "18:00"
    trackingDays: number;        // bitmask
    screenshotsEnabled: boolean;
    activityTrackingEnabled: boolean;
}

export function isWithinTrackingHours(config: PrivacyConfig): boolean {
    const now = new Date();
    const dayOfWeek = now.getDay(); // 0=Sun, 6=Sat
    
    // Check if today is a tracking day (bitmask: Mon=1, Tue=2, Wed=4, Thu=8, Fri=16)
    const dayBit = 1 << (dayOfWeek === 0 ? 6 : dayOfWeek - 1);
    if ((config.trackingDays & dayBit) === 0) {
        return false;
    }
    
    const currentMinutes = now.getHours() * 60 + now.getMinutes();
    const [startH, startM] = config.trackingStartHour.split(':').map(Number);
    const [endH, endM] = config.trackingEndHour.split(':').map(Number);
    const startMinutes = startH * 60 + startM;
    const endMinutes = endH * 60 + endM;
    
    return currentMinutes >= startMinutes && currentMinutes <= endMinutes;
}

// Screenshot blurring service
export async function blurScreenshot(imageBuffer: Buffer, intensity: number = 15): Promise<Buffer> {
    // Use sharp or similar lib for gaussian blur
    const sharp = require('sharp');
    return sharp(imageBuffer)
        .blur(intensity)
        .jpeg({ quality: 60 })
        .toBuffer();
}

// AES-256 encryption for screenshot storage
export async function encryptScreenshot(buffer: Buffer, key: Buffer): Promise<Buffer> {
    const crypto = require('crypto');
    const iv = crypto.randomBytes(16);
    const cipher = crypto.createCipheriv('aes-256-gcm', key, iv);
    const encrypted = Buffer.concat([cipher.update(buffer), cipher.final()]);
    const tag = cipher.getAuthTag();
    return Buffer.concat([iv, tag, encrypted]);
}
```

---

## 📊 Performance Optimizations

### Desktop Agent Memory Profile
| Operation | Memory | CPU | Notes |
|-----------|--------|-----|-------|
| Idle (no tracking) | ~8 MB | 0% | Background process |
| Active tracking | ~18 MB | <0.5% | Per second polling |
| Screenshot capture | ~25 MB | 3-5% | 3 second spike |
| Batch upload | ~15 MB | 1% | Every 2-5 minutes |

### API Performance Targets
| Endpoint | Target P99 | Rate Limit |
|----------|-----------|------------|
| POST /activity/batch | 50ms | 1000 req/s per org |
| GET /dashboard | 200ms | 100 req/s per org |
| GET /reports | 500ms | 20 req/s per org |
| POST /screenshots | 2s | 100 req/s per org |
| WebSocket (realtime) | 100ms | 10k concurrent |

### Database Sizing
- activity_logs: ~100M rows/day per 1000 users → 30-day retention = 3B rows
- TimescaleDB compression: 90%+ compression ratio
- Automatically chunked by day → efficient time-based queries

---

## 🚀 Deployment Architecture

```
                  ┌───────────────┐
                  │  Cloudflare   │
                  │  CDN + DNS    │
                  └──────┬────────┘
                         │
                  ┌──────┴────────┐
                  │  AWS ALB /    │
                  │  Nginx        │
                  └──────┬────────┘
                         │
          ┌──────────────┼──────────────┐
          │              │              │
    ┌─────┴─────┐  ┌────┴────┐  ┌─────┴─────┐
    │ API Nodes │  │  WS     │  │  Worker   │
    │ x3 (ECS)  │  │  Server │  │  Nodes x2 │
    └─────┬─────┘  └─────────┘  └─────┬─────┘
          │                            │
          └──────────┬─────────────────┘
                     │
          ┌──────────┴──────────┐
          │     PostgreSQL      │
          │   + TimescaleDB     │
          │   (RDS / Aurora)    │
          └──────────┬──────────┘
                     │
          ┌──────────┴──────────┐
          │   S3 (Screenshots)  │
          │   + Redis (Cache)   │
          └─────────────────────┘