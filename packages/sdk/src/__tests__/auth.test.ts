import { describe, it, expect, vi, beforeEach, afterEach } from "vitest";
import { createTokenFetcher } from "../auth";
import { VocalBridgeError, VocalBridgeErrorCode } from "../errors";

const mockTokenResponse = {
  url: "wss://test.voiceserver.example",
  token: "test-token",
  room_name: "test-room",
  participant_identity: "test-participant",
  expires_in: 3600,
  agent_mode: "cascaded_concierge",
};

describe("createTokenFetcher", () => {
  beforeEach(() => {
    vi.stubGlobal("fetch", vi.fn());
  });

  afterEach(() => {
    vi.restoreAllMocks();
  });

  describe("tokenProvider auth", () => {
    it("calls the provider function", async () => {
      const provider = vi.fn().mockResolvedValue(mockTokenResponse);
      const fetcher = createTokenFetcher(
        { tokenProvider: provider },
        "User",
      );

      const result = await fetcher();
      expect(result).toEqual(mockTokenResponse);
      expect(provider).toHaveBeenCalledOnce();
    });

    it("wraps provider errors", async () => {
      const provider = vi.fn().mockRejectedValue(new Error("boom"));
      const fetcher = createTokenFetcher(
        { tokenProvider: provider },
        "User",
      );

      await expect(fetcher()).rejects.toThrow(VocalBridgeError);
      await expect(fetcher()).rejects.toMatchObject({
        code: VocalBridgeErrorCode.TokenFetchFailed,
      });
    });
  });

  describe("tokenUrl auth", () => {
    it("calls the token URL with correct body", async () => {
      const mockFetch = vi.fn().mockResolvedValue({
        ok: true,
        json: () => Promise.resolve(mockTokenResponse),
      });
      vi.stubGlobal("fetch", mockFetch);

      const fetcher = createTokenFetcher(
        { tokenUrl: "/api/voice-token" },
        "Jane",
        "session-123",
      );
      const result = await fetcher();

      expect(result).toEqual(mockTokenResponse);
      expect(mockFetch).toHaveBeenCalledWith("/api/voice-token",
        expect.objectContaining({
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            participant_name: "Jane",
            session_id: "session-123",
          }),
        }),
      );
    });

    it("merges custom headers and body", async () => {
      const mockFetch = vi.fn().mockResolvedValue({
        ok: true,
        json: () => Promise.resolve(mockTokenResponse),
      });
      vi.stubGlobal("fetch", mockFetch);

      const fetcher = createTokenFetcher(
        {
          tokenUrl: "/api/token",
          headers: { Authorization: "Bearer xyz" },
          body: { custom: "field" },
        },
        "User",
      );
      await fetcher();

      expect(mockFetch).toHaveBeenCalledWith("/api/token",
        expect.objectContaining({
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            Authorization: "Bearer xyz",
          },
          body: JSON.stringify({
            participant_name: "User",
            custom: "field",
          }),
        }),
      );
    });
  });

  describe("apiKey auth", () => {
    it("calls the Vocal Bridge API with API key header", async () => {
      const mockFetch = vi.fn().mockResolvedValue({
        ok: true,
        json: () => Promise.resolve(mockTokenResponse),
      });
      vi.stubGlobal("fetch", mockFetch);

      const fetcher = createTokenFetcher(
        { apiKey: "vb_test_key" },
        "User",
      );
      await fetcher();

      expect(mockFetch).toHaveBeenCalledWith(
        "https://vocalbridgeai.com/api/v1/token",
        expect.objectContaining({
          method: "POST",
          headers: expect.objectContaining({
            "X-API-Key": "vb_test_key",
          }),
        }),
      );
    });

    it("includes X-Agent-Id when agentId is set", async () => {
      const mockFetch = vi.fn().mockResolvedValue({
        ok: true,
        json: () => Promise.resolve(mockTokenResponse),
      });
      vi.stubGlobal("fetch", mockFetch);

      const fetcher = createTokenFetcher(
        { apiKey: "vb_key", agentId: "agent-uuid" },
        "User",
      );
      await fetcher();

      expect(mockFetch).toHaveBeenCalledWith(
        expect.any(String),
        expect.objectContaining({
          headers: expect.objectContaining({
            "X-Agent-Id": "agent-uuid",
          }),
        }),
      );
    });

    it("maps 403 to UsageLimitExceeded", async () => {
      const mockFetch = vi.fn().mockResolvedValue({
        ok: false,
        status: 403,
        json: () => Promise.resolve({ detail: "Free tier limit" }),
      });
      vi.stubGlobal("fetch", mockFetch);

      const fetcher = createTokenFetcher(
        { apiKey: "vb_key" },
        "User",
      );

      await expect(fetcher()).rejects.toMatchObject({
        code: VocalBridgeErrorCode.UsageLimitExceeded,
      });
    });

    it("maps 404 to AgentNotFound", async () => {
      const mockFetch = vi.fn().mockResolvedValue({
        ok: false,
        status: 404,
        json: () => Promise.resolve({ detail: "Agent not found" }),
      });
      vi.stubGlobal("fetch", mockFetch);

      const fetcher = createTokenFetcher(
        { apiKey: "vb_key" },
        "User",
      );

      await expect(fetcher()).rejects.toMatchObject({
        code: VocalBridgeErrorCode.AgentNotFound,
      });
    });
  });

  describe("invalid auth", () => {
    it("throws for invalid config", () => {
      expect(() =>
        createTokenFetcher({} as any, "User"),
      ).toThrow(VocalBridgeError);
    });
  });
});
