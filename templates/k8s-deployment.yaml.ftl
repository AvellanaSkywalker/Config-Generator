apiVersion: apps/v1
kind: Deployment
metadata:
  name: ${name}-${environment}
spec:
  replicas: ${replicas}
  selector:
    matchLabels:
      app: ${name}-${environment}
  template:
    metadata:
      labels:
        app: ${name}-${environment}
    spec:
      containers:
        - name: ${name}
          image: "${image}"
          ports:
            - containerPort: ${port}
          env:
            - name: APP_ENVIRONMENT
              value: "${environment}"
