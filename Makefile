.PHONY: dev-backend dev-frontend

dev-backend:
	cd packages/hopmate_server && dart_frog dev

dev-frontend:
	cd packages/hopmate_app && flutter run -d chrome
