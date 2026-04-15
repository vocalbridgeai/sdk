import { createContext } from "react";
import type { VocalBridge } from "@vocalbridgeai/sdk";

export interface VocalBridgeContextValue {
  client: VocalBridge;
}

export const VocalBridgeContext =
  createContext<VocalBridgeContextValue | null>(null);
