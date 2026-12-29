package main

import (
	"bytes"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"
)

func TestHealthHandler(t *testing.T) {
	app := &App{}
	req := httptest.NewRequest(http.MethodGet, "/health", nil)
	rr := httptest.NewRecorder()

	app.HealthHandler(rr, req)

	if rr.Code != http.StatusOK {
		t.Fatalf("expected status %d, got %d", http.StatusOK, rr.Code)
	}

	var body map[string]string
	if err := json.Unmarshal(rr.Body.Bytes(), &body); err != nil {
		t.Fatalf("invalid JSON response: %v", err)
	}
	if body["status"] != "ok" || body["service"] != "donation-service" {
		t.Fatalf("unexpected body: %v", body)
	}
}

func TestReadyHandlerWithoutDB(t *testing.T) {
	app := &App{}
	req := httptest.NewRequest(http.MethodGet, "/ready", nil)
	rr := httptest.NewRecorder()

	app.ReadyHandler(rr, req)

	if rr.Code != http.StatusServiceUnavailable {
		t.Fatalf("expected status %d, got %d", http.StatusServiceUnavailable, rr.Code)
	}

	var body map[string]string
	if err := json.Unmarshal(rr.Body.Bytes(), &body); err != nil {
		t.Fatalf("invalid JSON response: %v", err)
	}
	if body["status"] != "unavailable" || body["service"] != "donation-service" {
		t.Fatalf("unexpected body: %v", body)
	}
}

func TestDonationHandlerValidation(t *testing.T) {
	app := &App{}
	cases := []struct {
		name    string
		payload string
	}{
		{"invalid JSON", `{invalid`},
		{"zero ngo_id", `{"ngo_id":0,"amount":50,"donor_name":"Maria"}`},
		{"negative ngo_id", `{"ngo_id":-1,"amount":50,"donor_name":"Maria"}`},
		{"zero amount", `{"ngo_id":1,"amount":0,"donor_name":"Maria"}`},
		{"negative amount", `{"ngo_id":1,"amount":-10,"donor_name":"Maria"}`},
		{"empty donor_name", `{"ngo_id":1,"amount":50,"donor_name":""}`},
		{"whitespace donor_name", `{"ngo_id":1,"amount":50,"donor_name":"   "}`},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			req := httptest.NewRequest(http.MethodPost, "/donations", bytes.NewBufferString(tc.payload))
			req.Header.Set("Content-Type", "application/json")
			rr := httptest.NewRecorder()

			app.DonationHandler(rr, req)

			if rr.Code != http.StatusBadRequest {
				t.Fatalf("expected status %d, got %d (body: %s)", http.StatusBadRequest, rr.Code, rr.Body.String())
			}
		})
	}
}

func TestDonationHandlerMethodNotAllowed(t *testing.T) {
	app := &App{}
	for _, method := range []string{http.MethodPut, http.MethodDelete, http.MethodPatch} {
		t.Run(method, func(t *testing.T) {
			req := httptest.NewRequest(method, "/donations", nil)
			rr := httptest.NewRecorder()

			app.DonationHandler(rr, req)

			if rr.Code != http.StatusMethodNotAllowed {
				t.Fatalf("expected status %d, got %d", http.StatusMethodNotAllowed, rr.Code)
			}
		})
	}
}
