.PHONY: dev-backend dev-frontend dev-pb dev dev-all test-api

dev-backend:
	cd packages/hopmate_server && set -a && . .env && set +a && dart_frog dev

dev-frontend:
	cd packages/hopmate_app && flutter run -d chrome

dev-pb:
	cd pocketbase && ./pocketbase serve

dev:
	make dev-pb & make dev-backend & wait

dev-all:
	make dev-pb & make dev-backend & make dev-frontend & wait

test-api:
	fish scripts/test_api.fish
