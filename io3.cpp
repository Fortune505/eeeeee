#include <iostream>
#include <locale.h>
#include <limits>

using namespace std;

const int MAX_SIZE = 10;

struct Cell {
    int cost;
    int shipment;
    bool isBasic;
};

struct Point {
    int i, j;
};

// Прототипы функций
void inputData(int& numSuppliers, int& numConsumers, int supply[], int demand[], Cell matrix[][MAX_SIZE]);
void addFictitiousSupplier(int& numSuppliers, int& numConsumers, int supply[], int demand[], Cell matrix[][MAX_SIZE]);
void buildInitialPlan(int numSuppliers, int numConsumers, int supply[], int demand[], Cell matrix[][MAX_SIZE]);
void calculatePotentials(int numSuppliers, int numConsumers, Cell matrix[][MAX_SIZE], double u[], double v[]);
void printEquations(int numSuppliers, int numConsumers, Cell matrix[][MAX_SIZE]);
void calculateEstimates(int numSuppliers, int numConsumers, Cell matrix[][MAX_SIZE], double u[], double v[], double estimates[][MAX_SIZE]);
void printEstimatesWithFormulas(int numSuppliers, int numConsumers, Cell matrix[][MAX_SIZE], double u[], double v[], double estimates[][MAX_SIZE], int iteration);
bool findImprovement(int numSuppliers, int numConsumers, Cell matrix[][MAX_SIZE], double estimates[][MAX_SIZE], int iteration);
bool findCycle(int numSuppliers, int numConsumers, Cell matrix[][MAX_SIZE], int startI, int startJ, Point cycle[], int& cycleSize);
void redistribute(int numSuppliers, int numConsumers, Cell matrix[][MAX_SIZE], Point cycle[], int cycleSize);
void printMatrix(int numSuppliers, int numConsumers, Cell matrix[][MAX_SIZE], int supply[], int demand[], const char* title);
int calculateRealCost(int numSuppliers, int numConsumers, Cell matrix[][MAX_SIZE]);
int min(int a, int b);

int main() {
    setlocale(LC_ALL, "Russian");

    int numSuppliers, numConsumers;
    int supply[MAX_SIZE], demand[MAX_SIZE];
    Cell matrix[MAX_SIZE][MAX_SIZE];

    inputData(numSuppliers, numConsumers, supply, demand, matrix);
    addFictitiousSupplier(numSuppliers, numConsumers, supply, demand, matrix);

    cout << "\n=== РЕШЕНИЕ ТРАНСПОРТНОЙ ЗАДАЧИ ===\n" << endl;
            // Шаг 1: Построение начального плана
        buildInitialPlan(numSuppliers, numConsumers, supply, demand, matrix);
        printMatrix(numSuppliers, numConsumers, matrix, supply, demand, "НАЧАЛЬНЫЙ ОПОРНЫЙ ПЛАН");

        // Запрос на продолжение
        char choice;
        cout << "\nПродолжить решение? (y/n): ";
        cin >> choice;
        if (choice == 'n' || choice == 'N') {
            cout << "Программа завершена.\n";
            return 0;
        }

        // Итерации улучшения
        int iteration = 1;
        while (true) {
            cout << "\n";
            for (int i = 0; i < 50; i++) cout << "=";
            cout << "\n=== ИТЕРАЦИЯ " << iteration << " ===\n";

            // Шаг 2: Вычисление потенциалов
            double u[MAX_SIZE], v[MAX_SIZE];
            calculatePotentials(numSuppliers, numConsumers, matrix, u, v);

            cout << "\n--- СИСТЕМА УРАВНЕНИЙ ---\n";
            printEquations(numSuppliers, numConsumers, matrix);

            cout << "\n--- РЕШЕНИЕ СИСТЕМЫ ---\n";
            cout << "u1 = 0 (принимаем)\n";
            for (int i = 0; i < numSuppliers; i++)
                if (u[i] != 1e9) cout << "u" << (i + 1) << " = " << u[i] << "\n";
            for (int j = 0; j < numConsumers; j++)
                if (v[j] != 1e9) cout << "v" << (j + 1) << " = " << v[j] << "\n";

            // Шаг 3: Вычисление оценок
            double estimates[MAX_SIZE][MAX_SIZE];
            calculateEstimates(numSuppliers, numConsumers, matrix, u, v, estimates);

            cout << "\n--- ВЫЧИСЛЕНИЕ ОЦЕНОК ---\n";
            printEstimatesWithFormulas(numSuppliers, numConsumers, matrix, u, v, estimates, iteration);

            cout << "\n--- МАТРИЦА ОЦЕНОК ---\n";
            cout << "     ";
            for (int j = 0; j < numConsumers; j++) cout << "B" << (j + 1) << "    ";
            cout << "\n";

            for (int i = 0; i < numSuppliers; i++) {
                cout << "A" << (i + 1) << "  ";
                for (int j = 0; j < numConsumers; j++) {
                    printf("%5.1f ", estimates[i][j]);
                }
                cout << "\n";
            }

            // Шаг 4: Проверка оптимальности и улучшение
            if (!findImprovement(numSuppliers, numConsumers, matrix, estimates, iteration)) {
                cout << "\n✓ Все оценки >= 0 - план оптимален!\n";
                break;
            }

            iteration++;
            if (iteration > 10) {
                cout << "\n⚠ Достигнуто максимальное число итераций\n";
                break;
            }
        }

        // Финальный результат
        int totalCost = calculateRealCost(numSuppliers, numConsumers, matrix);
        cout << "\n";
        for (int i = 0; i < 50; i++) cout << "=";
        cout << "\n=== ОПТИМАЛЬНОЕ РЕШЕНИЕ ===\n";
        printMatrix(numSuppliers, numConsumers, matrix, supply, demand, "ОПТИМАЛЬНЫЙ ПЛАН");
        cout << "\nОбщая стоимость перевозок: " << totalCost << " у.е.\n";

        cout << "\nДетализация перевозок:\n";
        for (int i = 0; i < numSuppliers; i++) {
            for (int j = 0; j < numConsumers; j++) {
                if (matrix[i][j].isBasic && matrix[i][j].shipment > 0 && matrix[i][j].cost > 0) {
                    cout << "A" << (i + 1) << " -> B" << (j + 1) << ": " << matrix[i][j].shipment
                        << " единиц (стоимость " << matrix[i][j].cost << ")\n";
                }
            }
        }
      

}

void inputData(int& numSuppliers, int& numConsumers, int supply[], int demand[], Cell matrix[][MAX_SIZE]) {
    cout << "=== ВВОД ДАННЫХ ===\n\n";

    cout << "Введите количество поставщиков: ";
    cin >> numSuppliers;
    cout << "Введите количество потребителей: ";
    cin >> numConsumers;

    cout << "\nЗАПАСЫ:\n";
    for (int i = 0; i < numSuppliers; i++) {
        cout << "Запас A" << (i + 1) << ": ";
        cin >> supply[i];
    }

    cout << "\nПОТРЕБНОСТИ:\n";
    for (int j = 0; j < numConsumers; j++) {
        cout << "Потребность B" << (j + 1) << ": ";
        cin >> demand[j];
    }

    cout << "\nМАТРИЦА СТОИМОСТЕЙ:\n";
    for (int i = 0; i < numSuppliers; i++) {
        cout << "A" << (i + 1) << ": ";
        for (int j = 0; j < numConsumers; j++) {
            cin >> matrix[i][j].cost;
            matrix[i][j].shipment = 0;
            matrix[i][j].isBasic = false;
        }
    }
}

void addFictitiousSupplier(int& numSuppliers, int& numConsumers, int supply[], int demand[], Cell matrix[][MAX_SIZE]) {
    int totalSupply = 0, totalDemand = 0;
    
    // Вычисляем суммы
    for (int i = 0; i < numSuppliers; i++) {
        totalSupply += supply[i];
    }
    for (int j = 0; j < numConsumers; j++) {
        totalDemand += demand[j];
    }

    cout << "\nСумма запасов: " << totalSupply;
    cout << "\nСумма потребностей: " << totalDemand;

    if (totalSupply < totalDemand) {
        int deficit = totalDemand - totalSupply;
        cout << "\nДефицит: " << deficit;
        cout << "\nДобавляем фиктивного поставщика A" << (numSuppliers + 1) << " с запасом " << deficit << "\n";

        supply[numSuppliers] = deficit;
        for (int j = 0; j < numConsumers; j++) {
            matrix[numSuppliers][j].cost = 0;
            matrix[numSuppliers][j].shipment = 0;
            matrix[numSuppliers][j].isBasic = false;
        }
        numSuppliers++;
    }
    else if (totalSupply > totalDemand) {
        int surplus = totalSupply - totalDemand;
        cout << "\nИзбыток: " << surplus;
        cout << "\nДобавляем фиктивного потребителя B" << (numConsumers + 1) << " с потребностью " << surplus << "\n";

        demand[numConsumers] = surplus;
        for (int i = 0; i < numSuppliers; i++) {
            matrix[i][numConsumers].cost = 0;
            matrix[i][numConsumers].shipment = 0;
            matrix[i][numConsumers].isBasic = false;
        }
        numConsumers++;
    }
    else {
        cout << "\nЗадача закрытая (суммы равны)\n";
    }
}

void buildInitialPlan(int numSuppliers, int numConsumers, int supply[], int demand[], Cell matrix[][MAX_SIZE]) {
    int tempSupply[MAX_SIZE], tempDemand[MAX_SIZE];
    for (int i = 0; i < numSuppliers; i++) tempSupply[i] = supply[i];
    for (int j = 0; j < numConsumers; j++) tempDemand[j] = demand[j];

    cout << "\nПостроение начального плана методом минимальной стоимости:\n";

    int totalBasicCells = 0;
    int maxBasicCells = numSuppliers + numConsumers - 1;

    // Ищем строку с нулевой стоимостью (фиктивный поставщик)
    int fictitiousRow = -1;
    for (int i = 0; i < numSuppliers; i++) {
        bool allZero = true;
        for (int j = 0; j < numConsumers; j++) {
            if (matrix[i][j].cost != 0) {
                allZero = false;
                break;
            }
        }
        if (allZero && tempSupply[i] > 0) {
            fictitiousRow = i;
            break;
        }
    }

    // Сначала распределяем реальных поставщиков методом минимальной стоимости
    while (totalBasicCells < maxBasicCells) {
        int minI = -1, minJ = -1;
        int minCost = numeric_limits<int>::max();

        // Ищем клетку с минимальной стоимостью среди реальных поставщиков
        for (int i = 0; i < numSuppliers; i++) {
            // Пропускаем фиктивного поставщика
            if (i == fictitiousRow) continue;
            
            for (int j = 0; j < numConsumers; j++) {
                if (tempSupply[i] > 0 && tempDemand[j] > 0 && matrix[i][j].cost > 0) {
                    if (matrix[i][j].cost < minCost) {
                        minCost = matrix[i][j].cost;
                        minI = i;
                        minJ = j;
                    }
                }
            }
        }

        // Если не нашли реальных поставщиков, распределяем фиктивного
        if (minI == -1) {
            if (fictitiousRow >= 0) {
                for (int j = 0; j < numConsumers && totalBasicCells < maxBasicCells && tempSupply[fictitiousRow] > 0; j++) {
                    if (tempDemand[j] > 0) {
                        int shipment = min(tempSupply[fictitiousRow], tempDemand[j]);
                        if (shipment > 0) {
                            matrix[fictitiousRow][j].shipment = shipment;
                            matrix[fictitiousRow][j].isBasic = true;
                            tempSupply[fictitiousRow] -= shipment;
                            tempDemand[j] -= shipment;
                            totalBasicCells++;
                            cout << "A" << (fictitiousRow + 1) << "B" << (j + 1) << " = " << shipment << " (фиктивный)\n";
                        }
                    }
                }
            }
            break;
        }

        int shipment = min(tempSupply[minI], tempDemand[minJ]);
        matrix[minI][minJ].shipment = shipment;
        matrix[minI][minJ].isBasic = true;
        tempSupply[minI] -= shipment;
        tempDemand[minJ] -= shipment;
        totalBasicCells++;

        cout << "A" << (minI + 1) << "B" << (minJ + 1) << " = " << shipment << " (стоимость " << minCost << ")\n";
    }

    // Добавляем базисные нули если нужно
    if (totalBasicCells < maxBasicCells) {
        cout << "Добавляем базисные нули...\n";
        for (int i = 0; i < numSuppliers && totalBasicCells < maxBasicCells; i++) {
            for (int j = 0; j < numConsumers && totalBasicCells < maxBasicCells; j++) {
                if (tempSupply[i] == 0 && tempDemand[j] == 0 && !matrix[i][j].isBasic) {
                    matrix[i][j].isBasic = true;
                    matrix[i][j].shipment = 0;
                    totalBasicCells++;
                    cout << "A" << (i + 1) << "B" << (j + 1) << " = 0 (базисный ноль)\n";
                }
            }
        }
    }
}

void calculatePotentials(int numSuppliers, int numConsumers, Cell matrix[][MAX_SIZE], double u[], double v[]) {
    for (int i = 0; i < numSuppliers; i++) u[i] = 1e9;
    for (int j = 0; j < numConsumers; j++) v[j] = 1e9;

    u[0] = 0; // u1 = 0

    bool changed;
    do {
        changed = false;

        for (int i = 0; i < numSuppliers; i++) {
            if (u[i] != 1e9) {
                for (int j = 0; j < numConsumers; j++) {
                    if (matrix[i][j].isBasic && v[j] == 1e9) {
                        // v[j] - u[i] = cost, значит v[j] = cost + u[i]
                        v[j] = matrix[i][j].cost + u[i];
                        changed = true;
                    }
                }
            }
        }

        for (int j = 0; j < numConsumers; j++) {
            if (v[j] != 1e9) {
                for (int i = 0; i < numSuppliers; i++) {
                    if (matrix[i][j].isBasic && u[i] == 1e9) {
                        // v[j] - u[i] = cost, значит u[i] = v[j] - cost
                        u[i] = v[j] - matrix[i][j].cost;
                        changed = true;
                    }
                }
            }
        }
    } while (changed);
}

void printEquations(int numSuppliers, int numConsumers, Cell matrix[][MAX_SIZE]) {
    cout << "Базисные переменные и уравнения:\n";
    int eqCount = 0;

    for (int i = 0; i < numSuppliers; i++) {
        for (int j = 0; j < numConsumers; j++) {
            if (matrix[i][j].isBasic) {
                eqCount++;
                cout << eqCount << ". C" << (i + 1) << (j + 1) << " = v" << (j + 1) << " - u" << (i + 1)
                    << " = " << matrix[i][j].cost << "\n";
            }
        }
    }
}

void calculateEstimates(int numSuppliers, int numConsumers, Cell matrix[][MAX_SIZE], double u[], double v[], double estimates[][MAX_SIZE]) {
    for (int i = 0; i < numSuppliers; i++) {
        for (int j = 0; j < numConsumers; j++) {
            estimates[i][j] = matrix[i][j].cost - (v[j] - u[i]);
        }
    }
}

void printEstimatesWithFormulas(int numSuppliers, int numConsumers, Cell matrix[][MAX_SIZE], double u[], double v[], double estimates[][MAX_SIZE], int iteration) {
    cout << "Формулы вычисления оценок:\n";
    cout << "C[" << iteration << "]ij = Cij - (vj - ui)\n\n";

    // Выводим все оценки по строкам
    for (int i = 0; i < numSuppliers; i++) {
        cout << "Строка A" << (i + 1) << ":\n";
        for (int j = 0; j < numConsumers; j++) {
            if (matrix[i][j].isBasic) {
                printf("C[%d]%d%d = %d - (%.1f - %.1f) = %.1f (базисная)\n",
                    iteration, i + 1, j + 1, matrix[i][j].cost, v[j], u[i], estimates[i][j]);
            }
            else {
                printf("C[%d]%d%d = %d - (%.1f - %.1f) = %.1f\n",
                    iteration, i + 1, j + 1, matrix[i][j].cost, v[j], u[i], estimates[i][j]);
            }
        }
        cout << "\n";
    }
}

bool findCycleDFS(int numSuppliers, int numConsumers, Cell matrix[][MAX_SIZE],
    int currentI, int currentJ, int startI, int startJ,
    Point path[], int& pathSize, bool visited[][MAX_SIZE], bool isRow) {

    // Если уже посещали эту клетку (кроме начальной), возвращаемся назад
    if (visited[currentI][currentJ] && !(currentI == startI && currentJ == startJ)) {
        return false;
    }

    if (pathSize >= MAX_SIZE * MAX_SIZE) {
        return false; // Защита от переполнения
    }

    visited[currentI][currentJ] = true;
    path[pathSize] = { currentI, currentJ };
    pathSize++;

    if (isRow) {
        // Ищем в столбцах базисные клетки (включая базисные нули)
        for (int j = 0; j < numConsumers; j++) {
            if (j != currentJ && matrix[currentI][j].isBasic) {
                if (findCycleDFS(numSuppliers, numConsumers, matrix, currentI, j, startI, startJ, path, pathSize, visited, false)) {
                    return true;
                }
            }
        }
    }
    else {
        // Ищем в строках базисные клетки (включая базисные нули)
        for (int i = 0; i < numSuppliers; i++) {
            if (i != currentI && matrix[i][currentJ].isBasic) {
                if (findCycleDFS(numSuppliers, numConsumers, matrix, i, currentJ, startI, startJ, path, pathSize, visited, true)) {
                    return true;
                }
            }
        }
        
        // Проверяем, можем ли мы вернуться к начальной точке через этот столбец
        // Начальная точка может быть не базисной, поэтому проверяем её отдельно
        if (currentJ == startJ && pathSize > 2 && currentI != startI) {
            // Мы в столбце начальной точки, но в другой строке
            // Можем вернуться к начальной точке (даже если она не базисная)
            path[pathSize] = { startI, startJ };
            pathSize++;
            return true; // Найден цикл
        }
    }

    pathSize--;
    visited[currentI][currentJ] = false;
    return false;
}

bool findCycle(int numSuppliers, int numConsumers, Cell matrix[][MAX_SIZE], int startI, int startJ, Point cycle[], int& cycleSize) {
    bool visited[MAX_SIZE][MAX_SIZE];
    for (int i = 0; i < numSuppliers; i++) {
        for (int j = 0; j < numConsumers; j++) {
            visited[i][j] = false;
        }
    }
    
    Point path[MAX_SIZE * MAX_SIZE];
    int pathSize = 0;
    cycleSize = 0;

    // Добавляем начальную клетку в путь
    path[pathSize] = { startI, startJ };
    pathSize++;
    visited[startI][startJ] = true;

    // Начинаем поиск с перехода по строке (ищем базисные клетки в строке startI)
    for (int j = 0; j < numConsumers; j++) {
        if (j != startJ && matrix[startI][j].isBasic) {
            if (findCycleDFS(numSuppliers, numConsumers, matrix, startI, j, startI, startJ, path, pathSize, visited, false)) {
                cycleSize = pathSize;
                for (int i = 0; i < pathSize; i++) {
                    cycle[i] = path[i];
                }
                return true;
            }
        }
    }

    return false;
}

void redistribute(int numSuppliers, int numConsumers, Cell matrix[][MAX_SIZE], Point cycle[], int cycleSize) {
    // Проверяем, не дублируется ли начальная точка в конце
    int actualCycleSize = cycleSize;
    if (cycleSize > 1) {
        Point start = cycle[0];
        Point last = cycle[cycleSize - 1];
        if (start.i == last.i && start.j == last.j) {
            actualCycleSize = cycleSize - 1; // Исключаем последнюю точку, если она совпадает с первой
        }
    }

    // Находим минимальную перевозку среди клеток со знаком "-"
    int theta = numeric_limits<int>::max();

    for (int k = 1; k < actualCycleSize; k += 2) { // Клетки с "-"
        Point p = cycle[k];
        if (matrix[p.i][p.j].shipment < theta) {
            theta = matrix[p.i][p.j].shipment;
        }
    }

    cout << "Определяем theta:\n";
    cout << "theta = min(";
    bool first = true;
    for (int k = 1; k < actualCycleSize; k += 2) {
        Point p = cycle[k];
        if (!first) cout << ", ";
        cout << matrix[p.i][p.j].shipment;
        first = false;
    }
    cout << ") = " << theta << "\n";

    // Сохраняем старые значения для вывода
    int oldShipments[MAX_SIZE * MAX_SIZE];
    for (int k = 0; k < actualCycleSize; k++) {
        Point p = cycle[k];
        oldShipments[k] = matrix[p.i][p.j].shipment;
    }

    // Перераспределяем перевозки
    for (int k = 0; k < actualCycleSize; k++) {
        Point p = cycle[k];
        if (k % 2 == 0) { // Клетки с "+"
            matrix[p.i][p.j].shipment += theta;
            matrix[p.i][p.j].isBasic = true;
        }
        else { // Клетки с "-"
            matrix[p.i][p.j].shipment -= theta;
            if (matrix[p.i][p.j].shipment == 0) {
                matrix[p.i][p.j].isBasic = false;
            }
        }
    }

    // Выводим результаты перераспределения
    cout << "\nРезультаты перераспределения:\n";
    for (int k = 0; k < actualCycleSize; k++) {
        Point p = cycle[k];
        int oldValue = oldShipments[k];
        int newValue = matrix[p.i][p.j].shipment;
        const char* operation = (k % 2 == 0) ? " + " : " - ";

        cout << "A" << (p.i + 1) << "B" << (p.j + 1) << ": "
            << oldValue << operation << theta << " = " << newValue << "\n";
    }
}

bool findImprovement(int numSuppliers, int numConsumers, Cell matrix[][MAX_SIZE], double estimates[][MAX_SIZE], int iteration) {
    // Ищем наибольшую отрицательную оценку
    double minEstimate = 0;
    int improveI = -1, improveJ = -1;

    for (int i = 0; i < numSuppliers; i++) {
        for (int j = 0; j < numConsumers; j++) {
            if (estimates[i][j] < minEstimate) {
                minEstimate = estimates[i][j];
                improveI = i;
                improveJ = j;
            }
        }
    }

    if (improveI == -1) return false;

    cout << "\n--- УЛУЧШЕНИЕ ПЛАНА ---\n";
    cout << "Наибольшая отрицательная оценка: C[" << iteration << "]" << (improveI + 1) << (improveJ + 1)
        << " = " << minEstimate << "\n";

    // Ищем цикл для улучшения
    Point cycle[MAX_SIZE * MAX_SIZE];
    int cycleSize = 0;
    if (findCycle(numSuppliers, numConsumers, matrix, improveI, improveJ, cycle, cycleSize)) {
        cout << "\n--- ПОСТРОЕНИЕ ЦИКЛА ---\n";
        cout << "Цикл для клетки A" << (improveI + 1) << "B" << (improveJ + 1) << ":\n";

        // Выводим цикл
        for (int k = 0; k < cycleSize; k++) {
            Point p = cycle[k];
            if (k > 0) cout << " -> ";
            cout << "A" << (p.i + 1) << "B" << (p.j + 1);
            if (k == 0) cout << "[+]";
            else if (k % 2 == 0) cout << "[+]";
            else cout << "[-]";
        }
        cout << "\n";

        cout << "\n--- ПЕРЕРАСПРЕДЕЛЕНИЕ ---\n";
        redistribute(numSuppliers, numConsumers, matrix, cycle, cycleSize);

        // Создаем пустые массивы для вывода (не используем supply и demand)
        int dummySupply[MAX_SIZE] = {0};
        int dummyDemand[MAX_SIZE] = {0};
        printMatrix(numSuppliers, numConsumers, matrix, dummySupply, dummyDemand, "ПЛАН ПОСЛЕ УЛУЧШЕНИЯ");

        return true;
    }
    else {
        cout << "Не удалось найти цикл для улучшения\n";
        return false;
    }
}

void printMatrix(int numSuppliers, int numConsumers, Cell matrix[][MAX_SIZE], int supply[], int demand[], const char* title) {
    cout << "\n" << title << "\n";
    cout << "     ";
    for (int j = 0; j < numConsumers; j++) cout << "B" << (j + 1) << "    ";
    cout << "\n";

    for (int i = 0; i < numSuppliers; i++) {
        cout << "A" << (i + 1) << "  ";
        for (int j = 0; j < numConsumers; j++) {
            if (matrix[i][j].isBasic) {
                if (matrix[i][j].shipment == 0) {
                    cout << matrix[i][j].cost << "[0_]  ";
                }
                else {
                    cout << matrix[i][j].cost << "[" << matrix[i][j].shipment << "]  ";
                }
            }
            else {
                cout << matrix[i][j].cost << "[0]  ";
            }
        }
        cout << "\n";
    }
}

int calculateRealCost(int numSuppliers, int numConsumers, Cell matrix[][MAX_SIZE]) {
    int total = 0;
    for (int i = 0; i < numSuppliers; i++) {
        for (int j = 0; j < numConsumers; j++) {
            if (matrix[i][j].cost > 0) {
                total += matrix[i][j].cost * matrix[i][j].shipment;
            }
        }
    }
    return total;
}

int min(int a, int b) {
    return (a < b) ? a : b;
}