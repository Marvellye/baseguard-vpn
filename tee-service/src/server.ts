import "dotenv/config";
import express from "express";
import cors from "cors";
import { ethers } from "ethers";

const app = express();
app.use(cors());
app.use(express.json());

const PORT = process.env.HTTP_PORT || 8080;

// Configuration from .env
const WG_PUBKEY = process.env.WIREGUARD_PUBKEY || "YOUR_WIREGUARD_PUBLIC_KEY";
const NODE_ENDPOINT = process.env.NODE_ENDPOINT || "127.0.0.1:51820";

// In-memory peer tracking (for simulation)
const peers = new Map<string, string>(); // pubkey -> assigned_ip

let nextIp = 100;

console.log("=== BaseGuard VPN TEE Service API ===");

// Landing Page
app.get("/", (req, res) => {
  res.send(`
    <!DOCTYPE html>
    <html lang="en">
    <head>
        <meta charset="UTF-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <title>BaseGuard TEE Service</title>
        <style>
            body {
                font-family: 'Inter', system-ui, -apple-system, sans-serif;
                background: linear-gradient(135deg, #0f172a 0%, #1e1b4b 100%);
                color: white;
                display: flex;
                flex-direction: column;
                align-items: center;
                justify-content: center;
                height: 100vh;
                margin: 0;
                overflow: hidden;
            }
            .container {
                text-align: center;
                padding: 2rem;
                background: rgba(255, 255, 255, 0.05);
                backdrop-filter: blur(10px);
                border-radius: 24px;
                border: 1px solid rgba(255, 255, 255, 0.1);
                box-shadow: 0 25px 50px -12px rgba(0, 0, 0, 0.5);
                max-width: 500px;
                width: 90%;
            }
            .logo {
                width: 120px;
                height: 120px;
                margin-bottom: 1.5rem;
                filter: drop-shadow(0 0 20px rgba(59, 130, 246, 0.5));
            }
            h1 {
                font-size: 2.5rem;
                margin: 0 0 0.5rem 0;
                background: linear-gradient(to right, #60a5fa, #f97316);
                -webkit-background-clip: text;
                -webkit-text-fill-color: transparent;
                letter-spacing: -0.025em;
            }
            p {
                color: #94a3b8;
                font-size: 1.1rem;
                margin-bottom: 2rem;
            }
            .status {
                display: inline-flex;
                align-items: center;
                gap: 0.5rem;
                padding: 0.5rem 1rem;
                background: rgba(34, 197, 94, 0.1);
                color: #4ade80;
                border-radius: 9999px;
                font-weight: 600;
                font-size: 0.875rem;
            }
            .status-dot {
                width: 8px;
                height: 8px;
                background: #22c55e;
                border-radius: 50%;
                box-shadow: 0 0 10px #22c55e;
            }
        </style>
    </head>
    <body>
        <div class="container">
            <svg class="logo" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
                <path d="M12 2L3 7V12C3 17.5 7 21 12 22C17 21 21 17.5 21 12V7L12 2Z" fill="#3B82F6" fill-opacity="0.2" stroke="#3B82F6" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
                <path d="M12 12L16 16M12 12L8 16M12 12V6" stroke="#F97316" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
            </svg>
            <h1>Base Guard</h1>
            <p>Secure TEE-Powered VPN Node</p>
            <div class="status">
                <div class="status-dot"></div>
                NODE ACTIVE
            </div>
        </div>
    </body>
    </html>
  `);
});


/**
 * GET /v1/rp-context
 * Returns World ID context for the client to generate a proof.
 */
app.get("/v1/rp-context", (req, res) => {
  console.log("[API] GET /v1/rp-context");
  res.json({
    rp_id: "baseguard-vpn",
    nonce: ethers.hexlify(ethers.randomBytes(32)),
    created_at: Math.floor(Date.now() / 1000),
    expires_at: Math.floor(Date.now() / 1000) + 3600,
    signature: "0x...", // Mock signature
    action: "baseguard-vpn-connect"
  });
});

/**
 * POST /v1/register
 * Client submits their public key to get an assigned IP and server info.
 */
app.post("/v1/register", async (req, res) => {
  const { public_key, world_proof } = req.body;

  if (!public_key) {
    return res.status(400).json({ error: "Missing public_key" });
  }

  console.log(`[API] Registering peer: ${public_key}`);

  // In a real TEE, we would verify the world_proof here if NODE_HUMAN_ONLY is true.
  if (process.env.NODE_HUMAN_ONLY === "true" && !world_proof) {
    return res.status(403).json({ error: "Human verification required" });
  }

  // Assign a fake internal IP for simulation
  let assignedIp = peers.get(public_key);
  if (!assignedIp) {
    assignedIp = `10.0.0.${nextIp++}/32`;
    peers.set(public_key, assignedIp);
    
    // In a real Linux setup, we would run:
    // exec(`sudo wg set wg0 peer ${public_key} allowed-ips ${assignedIp}`);
    console.log(`[Sim] Peer added: ${public_key} -> ${assignedIp}`);
  }

  res.json({
    server_public_key: WG_PUBKEY,
    endpoint: NODE_ENDPOINT,
    assigned_ip: assignedIp
  });
});

/**
 * POST /v1/payment
 * Future endpoint for processing EIP-3009 authorizations.
 */
app.post("/v1/payment", (req, res) => {
  console.log("[API] Received payment authorization:", req.body);
  res.json({ status: "success" });
});

app.listen(PORT, () => {
  console.log(`[Server] API listening on port ${PORT}`);
  console.log(`[Server] Endpoint: ${NODE_ENDPOINT}`);
  console.log(`[Server] PubKey:   ${WG_PUBKEY}`);
});
