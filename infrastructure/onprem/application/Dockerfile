FROM busybox:1.36

RUN mkdir -p /www && printf '%s\n' '<!doctype html><html><head><title>On-prem HTTP Application</title></head><body><h1>Hello from the on-prem cluster</h1><p>This response is served by a plain Docker container.</p></body></html>' > /www/index.html

EXPOSE 8080
CMD ["httpd", "-f", "-p", "8080", "-h", "/www"]
