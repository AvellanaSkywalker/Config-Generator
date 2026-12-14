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
      automountServiceAccountToken: false
      securityContext:
        runAsNonRoot: true
        runAsUser: 101
        runAsGroup: 101
        fsGroup: 101
        seccompProfile:
          type: RuntimeDefault
      containers:
        - name: ${name}
          image: "${image}"
          securityContext:
            allowPrivilegeEscalation: false
            readOnlyRootFilesystem: true
            capabilities:
              drop: ["ALL"]
          resources:
            requests:
              cpu: 50m
              memory: 32Mi
            limits:
              cpu: 250m
              memory: 128Mi
          ports:
            - containerPort: ${port}
          env:
            - name: APP_ENVIRONMENT
              value: "${environment}"
          volumeMounts:
            - name: tmp
              mountPath: /tmp
      volumes:
        - name: tmp
          emptyDir:
            sizeLimit: 32Mi
