FROM eclipse-temurin:25-jdk-alpine AS build
WORKDIR /app
COPY .mvn .mvn
COPY mvnw pom.xml ./
RUN ./mvnw dependency:go-offline -B
COPY src ./src
RUN ./mvnw -DskipTests package

FROM ibm-semeru-runtimes:open-25-jre-noble
RUN useradd --system --user-group app
WORKDIR /app
COPY --from=build --chown=app:app /app/target/springboot-api-*.jar app.jar
USER app
EXPOSE 8080
CMD ["java", \
  "-Xms128m", "-Xmx512m", \
  "-Xtune:virtualized", \
  "-jar", "app.jar"]
